import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../data.dart';
import '../student.dart';
import '../widgets/avatar.dart';

/// Tap a student -> full profile in a bottom sheet with ghost Edit / Delete buttons.
void showStudentProfile(BuildContext context, Student s) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _ProfileSheet(id: s.id),
  );
}

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: Listenable.merge([store, lang]),
      builder: (context, _) {
        final _ = Theme.of(context);
        final s = store.byId(id);
        final t = lang.t;
        if (s == null) return const SizedBox(height: 120);
        Widget row(IconData i, String label, String v) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Icon(i, size: 20, color: T.mutedFg),
                const SizedBox(width: 12),
                Text(t(label), style: TextStyle(fontSize: 13, color: T.mutedFg)),
                const SizedBox(width: 12),
                Expanded(child: Text(v.isEmpty ? '—' : v, textAlign: TextAlign.end, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
              ]),
            );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            StudentAvatar(s, radius: 52),
            const SizedBox(height: 12),
            Text(s.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('${s.className} · ${t('Roll')} ${s.roll}', style: TextStyle(color: T.mutedFg, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            row(Icons.phone_rounded, 'Phone', s.phone),
            row(Icons.family_restroom_rounded, 'Guardian', s.guardian),
            row(Icons.home_rounded, 'Address', s.address),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showEditStudent(context, s),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: Text(t('Edit')),
                  style: _ghost(T.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, s),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(t('Delete')),
                  style: _ghost(T.destructive),
                ),
              ),
            ]),
          ]),
        );
      },
    );
  }
}

ButtonStyle _ghost(Color c) => OutlinedButton.styleFrom(
      foregroundColor: c,
      backgroundColor: Colors.transparent,
      side: BorderSide(color: c.withValues(alpha: 0.55), width: 1.4),
      minimumSize: const Size.fromHeight(48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );

Future<void> _confirmDelete(BuildContext context, Student s) async {
  final t = lang.t;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t('Delete student?')),
      content: Text('${s.name} ${t('will move to the Recycle Bin. You can restore it later.')}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: T.destructive),
          child: Text(t('Delete')),
        ),
      ],
    ),
  );
  if (ok != true) return;
  HapticFeedback.mediumImpact();
  await store.softDelete(s);
  if (!context.mounted) return;
  Navigator.of(context).pop(); // close the profile sheet
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(t('Moved to Recycle Bin')),
      action: SnackBarAction(label: t('Undo'), onPressed: () => store.restore(s)),
    ));
}

Future<void> showEditStudent(BuildContext context, Student s) async {
  await showDialog<void>(context: context, builder: (_) => _EditDialog(student: s));
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.student});
  final Student student;
  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.student.name);
  late final _roll = TextEditingController(text: '${widget.student.roll}');
  late final _phone = TextEditingController(text: widget.student.phone);
  late final _guardian = TextEditingController(text: widget.student.guardian);
  late final _address = TextEditingController(text: widget.student.address);
  late String _class = classNames.contains(widget.student.className) ? widget.student.className : classNames.first;
  File? _photo;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _roll, _phone, _guardian, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 400, maxHeight: 400, imageQuality: 80);
    if (x != null) setState(() => _photo = File(x.path));
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final next = widget.student.copyWith(
      name: _name.text.trim(),
      className: _class,
      roll: int.tryParse(_roll.text.trim()) ?? widget.student.roll,
      phone: _phone.text.trim(),
      guardian: _guardian.text.trim(),
      address: _address.text.trim(),
    );
    await store.save(next);
    if (_photo != null) await store.setPhoto(next, _photo!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final t = lang.t;
    InputDecoration deco(String l) => InputDecoration(labelText: t(l), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)));
    final preview = widget.student.copyWith(avatarUrl: _photo?.path ?? widget.student.avatarUrl);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t('Edit student')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(onTap: _pick, child: Stack(alignment: Alignment.bottomRight, children: [
            StudentAvatar(preview, radius: 40),
            CircleAvatar(radius: 13, backgroundColor: T.primary, child: Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white)),
          ])),
          TextButton(onPressed: _pick, child: Text(t('Change photo'))),
          TextField(controller: _name, decoration: deco('Name')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _class,
            decoration: deco('Class'),
            items: [for (final c in classNames) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => _class = v ?? _class),
          ),
          const SizedBox(height: 10),
          TextField(controller: _roll, keyboardType: TextInputType.number, decoration: deco('Roll')),
          const SizedBox(height: 10),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: deco('Phone')),
          const SizedBox(height: 10),
          TextField(controller: _guardian, decoration: deco('Guardian')),
          const SizedBox(height: 10),
          TextField(controller: _address, decoration: deco('Address')),
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(t('Cancel'))),
        FilledButton(onPressed: _saving ? null : _save, child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(t('Save'))),
      ],
    );
  }
}
