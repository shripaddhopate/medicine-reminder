import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../models/medicine.dart';
import '../../models/reminder_time.dart';
import '../../utils/date_utils.dart';
import '../theme.dart';
import '../widgets/dose_card.dart' show iconForType;

/// Add a new medicine, or edit / delete an existing one.
class MedicineFormScreen extends StatefulWidget {
  const MedicineFormScreen({super.key, required this.services, this.existing});

  final AppServices services;
  final Medicine? existing;

  @override
  State<MedicineFormScreen> createState() => _MedicineFormScreenState();
}

class _MedicineFormScreenState extends State<MedicineFormScreen> {
  static const _otherFood = 'Other';

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _notes;
  late final TextEditingController _customFood;

  late MedicineType _type;
  late List<ReminderTime> _times;
  late String _foodChoice; // a preset, _otherFood, or '' (none)
  late DateTime _startDate;
  DateTime? _endDate;
  late bool _active;
  bool _saving = false;
  String? _timesError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    final today = dateOnly(widget.services.medicines.now());
    _name = TextEditingController(text: m?.name ?? '');
    _dosage = TextEditingController(text: m?.dosage ?? '');
    _notes = TextEditingController(text: m?.notes ?? '');
    _type = m?.type ?? MedicineType.tablet;
    _times = List.of(m?.reminderTimes ?? const <ReminderTime>[]);
    final food = m?.foodInstructions ?? '';
    if (food.isEmpty || FoodInstructions.presets.contains(food)) {
      _foodChoice = food;
      _customFood = TextEditingController();
    } else {
      _foodChoice = _otherFood;
      _customFood = TextEditingController(text: food);
    }
    _startDate = m?.startDate ?? today;
    _endDate = m?.endDate;
    _active = m?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _notes.dispose();
    _customFood.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Choose reminder time',
      initialEntryMode: TimePickerEntryMode.dial,
    );
    if (picked == null) return;
    final t = ReminderTime(picked.hour, picked.minute);
    setState(() {
      _times = ReminderTime.normalize([..._times, t]);
      _timesError = null;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Start date' : 'End date',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = dateOnly(picked);
        if (_endDate != null && _endDate!.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = dateOnly(picked);
      }
    });
  }

  String get _foodText {
    if (_foodChoice == _otherFood) return _customFood.text.trim();
    return _foodChoice;
  }

  Future<void> _save() async {
    final validForm = _formKey.currentState?.validate() ?? false;
    setState(() {
      _timesError = _times.isEmpty ? 'Please add at least one reminder time' : null;
    });
    if (!validForm || _times.isEmpty) return;
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      _showMessage('End date cannot be before start date.');
      return;
    }

    setState(() => _saving = true);
    final now = widget.services.medicines.now();
    final base = widget.existing;
    final medicine = Medicine(
      id: base?.id,
      name: _name.text.trim(),
      type: _type,
      dosage: _dosage.text.trim(),
      reminderTimes: _times,
      foodInstructions: _foodText,
      notes: _notes.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      isActive: _active,
      createdAt: base?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      if (_isEdit) {
        await widget.services.medicines.updateMedicine(medicine);
      } else {
        await widget.services.medicines.addMedicine(medicine);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Could not save. Please try again.');
    }
  }

  Future<void> _delete() async {
    final m = widget.existing!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${m.name}?'),
        content: const Text(
          'Reminders for this medicine will stop.\n\n'
          'Past records stay in History.\n\n'
          'Tip: if the doctor only paused it, switch it to "Not active" instead.',
          style: TextStyle(fontSize: 19),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.missed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _saving = true);
    await widget.services.medicines.deleteMedicine(m);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit medicine' : 'Add medicine')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const _Section('Medicine name'),
            TextFormField(
              controller: _name,
              style: const TextStyle(fontSize: 21),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'As written on the strip / bottle'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Please enter the medicine name' : null,
            ),
            const _Section('Type'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in MedicineType.values)
                  ChoiceChip(
                    avatar: Icon(iconForType(t), size: 24),
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            const _Section('Dosage'),
            TextFormField(
              controller: _dosage,
              style: const TextStyle(fontSize: 21),
              decoration: const InputDecoration(
                hintText: 'e.g. 1 tablet, 2 capsules, 5 ml',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Please enter the dosage' : null,
            ),
            const _Section('Reminder times'),
            if (_times.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('No times added yet.', style: TextStyle(fontSize: 18)),
              ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in _times)
                  InputChip(
                    avatar: const Icon(Icons.alarm, size: 24),
                    label: Text(formatReminderTime(t),
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                    onDeleted: () => setState(() => _times = List.of(_times)..remove(t)),
                    deleteButtonTooltipMessage: 'Remove time',
                  ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _addTime,
              icon: const Icon(Icons.add_alarm, size: 28),
              label: const Text('Add a time'),
            ),
            if (_timesError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_timesError!,
                    style: TextStyle(fontSize: 17, color: Theme.of(context).colorScheme.error)),
              ),
            const _Section('Food instructions'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final f in [...FoodInstructions.presets, _otherFood])
                  ChoiceChip(
                    label: Text(f),
                    selected: _foodChoice == f,
                    onSelected: (sel) => setState(() => _foodChoice = sel ? f : ''),
                  ),
              ],
            ),
            if (_foodChoice == _otherFood) ...[
              const SizedBox(height: 10),
              TextFormField(
                controller: _customFood,
                style: const TextStyle(fontSize: 21),
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'e.g. After breakfast'),
              ),
            ],
            const _Section('Notes (optional)'),
            TextFormField(
              controller: _notes,
              style: const TextStyle(fontSize: 20),
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(hintText: 'e.g. Prescribed by Dr. ...'),
            ),
            const _Section('Dates'),
            _DateRow(
              label: 'Start',
              value: formatShortDate(_startDate),
              onTap: () => _pickDate(isStart: true),
            ),
            const SizedBox(height: 10),
            _DateRow(
              label: 'End',
              value: _endDate == null ? 'No end date' : formatShortDate(_endDate!),
              onTap: () => _pickDate(isStart: false),
              onClear: _endDate == null ? null : () => setState(() => _endDate = null),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black26),
              ),
              child: SwitchListTile(
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                title: Text(_active ? 'Active' : 'Not active (paused)', style: text.titleMedium),
                subtitle: const Text('Reminders only for active medicines',
                    style: TextStyle(fontSize: 17)),
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              height: 68,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save, size: 30),
                label: Text(_isEdit ? 'Save changes' : 'Save medicine'),
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _saving ? null : _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.missed,
                  side: const BorderSide(color: AppColors.missed, width: 2),
                ),
                icon: const Icon(Icons.delete_outline, size: 28),
                label: const Text('Delete medicine'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.value, required this.onTap, this.onClear});

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onTap,
            icon: const Icon(Icons.calendar_today),
            label: Text(value),
          ),
        ),
        if (onClear != null)
          IconButton(
            tooltip: 'Remove end date',
            iconSize: 30,
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}
