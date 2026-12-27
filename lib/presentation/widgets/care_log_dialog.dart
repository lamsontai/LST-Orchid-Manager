import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';

class CareLogResult {
  final String ngayThucHien;
  final String loaiSuKien;
  final String noiDung;

  const CareLogResult({
    required this.ngayThucHien,
    required this.loaiSuKien,
    required this.noiDung,
  });
}

class CareLogDialog extends StatefulWidget {
  const CareLogDialog({super.key});

  @override
  State<CareLogDialog> createState() => _CareLogDialogState();
}

class _CareLogDialogState extends State<CareLogDialog> {
  String _selectedType = AppConstants.careEventTypes.first;
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2010),
      lastDate: DateTime(2100),
      locale: const Locale('vi', 'VN'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ghi nhận chăm sóc'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: _selectedType,
              decoration: const InputDecoration(labelText: 'Loại sự kiện'),
              items: AppConstants.careEventTypes
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedType = v);
              },
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Ngày thực hiện',
                  suffixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(_selectedDate))),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Chi tiết chăm sóc / ghi chú',
                hintText: 'VD: Bón phân 20-20-20 liều 1g/lít, thay giá thể vỏ thông...',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(
              context,
              CareLogResult(
                ngayThucHien: AppFormatters.formatDateIso(_selectedDate),
                loaiSuKien: _selectedType,
                noiDung: _noteController.text.trim(),
              ),
            );
          },
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
