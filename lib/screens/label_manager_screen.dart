import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/gen/app_localizations.dart';
import '../providers/library_provider.dart';
import '../services/db_helper.dart';

/// Local label tools. No song is removed here; only label names change.
class LabelManagerScreen extends StatefulWidget {
  const LabelManagerScreen({super.key});

  @override
  State<LabelManagerScreen> createState() => _LabelManagerScreenState();
}

class _LabelManagerScreenState extends State<LabelManagerScreen> {
  List<String> _labels = const [];
  Map<String, int> _colors = const {};

  Future<void> _load() async {
    _labels = await DBHelper.instance.getDistinctLabels();
    _colors = await DBHelper.instance.getLabelColors();
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _pickColor(String label) async {
    const colors = <int>[
      0xFF6750A4, 0xFF0066CC, 0xFF00897B, 0xFF2E7D32,
      0xFFE65100, 0xFFC62828, 0xFF6A1B9A, 0xFFAD1457,
    ];
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(AppLocalizations.of(context)!.labelColors),
        children: [
          for (final value in colors)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, value),
              child: Row(
                children: [
                  CircleAvatar(
                      backgroundColor: Color(value), radius: 10),
                  const SizedBox(width: 12),
                  Text(value.toRadixString(16).toUpperCase()),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await DBHelper.instance.setLabelColor(label, picked);
    await _load();
  }

  Future<void> _afterChange() async {
    // Callers run this after an awaited DB write; the screen may be gone.
    if (!mounted) return;
    await context.read<LibraryProvider>().loadFromDb();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.manageLabels)),
      body: _labels.isEmpty
          ? Center(child: Text(l.noItems))
          : ListView.builder(
              itemCount: _labels.length,
              itemBuilder: (context, i) {
                final label = _labels[i];
                return ListTile(
                  leading: Icon(
                    Icons.label,
                    color: _colors[label] == null
                        ? null
                        : Color(_colors[label]!),
                  ),
                  // Four trailing buttons leave the title only a sliver
                  // of width on a narrow phone, so a long label must
                  // ellipsize on one line instead of wrapping word by
                  // word at a large text scale.
                  title: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.palette_outlined),
                        tooltip: AppLocalizations.of(context)!.labelColors,
                        onPressed: () => _pickColor(label),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: l.renameLabel,
                        onPressed: () async {
                          final controller = TextEditingController(text: label);
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(l.renameLabel),
                              content: TextField(
                                controller: controller,
                                decoration: InputDecoration(
                                    labelText: l.labelName),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(l.cancel),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(l.save),
                                ),
                              ],
                            ),
                          );
                          final next = controller.text.trim();
                          controller.dispose();
                          if (ok != true || !mounted) return;
                          if (next.isEmpty || next == label) return;
                          await DBHelper.instance.renameLabel(label, next);
                          await _afterChange();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.merge_type),
                        tooltip: l.mergeLabel,
                        onPressed: () async {
                          final targets = _labels
                              .where((item) => item != label)
                              .toList();
                          if (targets.isEmpty) return;
                          final target = await showDialog<String>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                              title: Text('${l.mergeInto} $label'),
                              children: [
                                for (final item in targets)
                                  SimpleDialogOption(
                                    onPressed: () => Navigator.pop(ctx, item),
                                    child: Text(item),
                                  ),
                              ],
                            ),
                          );
                          if (target == null || !context.mounted) return;
                          final labels = AppLocalizations.of(context)!;
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(l.mergeLabel),
                              content: Text(l.mergeInto(target)),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(labels.cancel),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(labels.save),
                                ),
                              ],
                            ),
                          );
                          if (ok != true || !mounted) return;
                          await DBHelper.instance.mergeLabels(label, target);
                          await _afterChange();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: l.removeLabel,
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(l.removeLabel),
                              content: Text(l.destructiveConfirmMessage(label)),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(l.cancel),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(l.delete),
                                ),
                              ],
                            ),
                          );
                          if (ok != true || !mounted) return;
                          await DBHelper.instance.deleteLabel(label);
                          await _afterChange();
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
