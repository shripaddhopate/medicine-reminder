import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../models/medicine.dart';
import '../../utils/date_utils.dart';
import '../theme.dart';
import '../widgets/dose_card.dart' show iconForType;
import 'medicine_form_screen.dart';

/// All saved medicines (active and paused). Tap one to edit or delete it.
class MedicinesListScreen extends StatefulWidget {
  const MedicinesListScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<MedicinesListScreen> createState() => _MedicinesListScreenState();
}

class _MedicinesListScreenState extends State<MedicinesListScreen> {
  List<Medicine>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.services.medicines.allMedicines();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _edit(Medicine? m) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MedicineFormScreen(services: widget.services, existing: m),
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('My medicines')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No medicines added yet.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 21)),
                  ),
                for (final m in items) _MedicineTile(medicine: m, onTap: () => _edit(m)),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: () => _edit(null),
            icon: const Icon(Icons.add, size: 30),
            label: const Text('Add medicine'),
          ),
        ),
      ),
    );
  }
}

class _MedicineTile extends StatelessWidget {
  const _MedicineTile({required this.medicine, required this.onTap});

  final Medicine medicine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = medicine;
    final times = m.reminderTimes.map(formatReminderTime).join(',  ');
    final ended = m.endDate != null &&
        dateOnly(m.endDate!).isBefore(dateOnly(DateTime.now()));
    final String state;
    final Color stateColor;
    if (!m.isActive) {
      state = 'Not active';
      stateColor = AppColors.upcoming;
    } else if (ended) {
      state = 'Course finished';
      stateColor = AppColors.upcoming;
    } else {
      state = 'Active';
      stateColor = AppColors.taken;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(iconForType(m.type), size: 36, color: AppColors.primary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('${m.dosage}  ·  ${m.type.label}',
                          style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 4),
                      Text(times,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(state,
                          style: TextStyle(
                              fontSize: 17, color: stateColor, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Icon(Icons.edit, size: 30, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
