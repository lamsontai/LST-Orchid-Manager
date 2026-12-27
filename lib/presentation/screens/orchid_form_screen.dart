import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid.dart';
import '../../data/models/orchid_image.dart';
import '../../providers/app_provider.dart';

class _PendingImage {
  final File file;
  String loaiAnh;

  _PendingImage({required this.file, required this.loaiAnh});
}

class OrchidFormScreen extends StatefulWidget {
  final Orchid? existingOrchid;

  const OrchidFormScreen({super.key, this.existingOrchid});

  @override
  State<OrchidFormScreen> createState() => _OrchidFormScreenState();
}

class _OrchidFormScreenState extends State<OrchidFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();

  late TextEditingController _maCayCtrl;
  late TextEditingController _tenCayCtrl;
  late TextEditingController _maChauCtrl;
  late TextEditingController _nguonGocCtrl;
  late TextEditingController _giaMuaCtrl;
  late TextEditingController _mauHoaCtrl;
  late TextEditingController _viTriCtrl;
  late TextEditingController _ghiChuCtrl;

  String? _ngaySoHuu;
  String? _ngayNoHoa;
  String _tinhTrang = AppConstants.orchidStatuses.first;
  String _selectedImageType = AppConstants.imageCategories.first;

  final List<_PendingImage> _pendingImages = [];
  bool _isSaving = false;

  bool get _isEdit => widget.existingOrchid != null;

  @override
  void initState() {
    super.initState();
    final o = widget.existingOrchid;
    _maCayCtrl = TextEditingController(text: o?.maCay ?? '');
    _tenCayCtrl = TextEditingController(text: o?.tenCay ?? '');
    _maChauCtrl = TextEditingController(text: o?.maChau ?? '');
    _nguonGocCtrl = TextEditingController(text: o?.nguonGoc ?? '');
    _giaMuaCtrl = TextEditingController(text: o != null && o.giaMua > 0 ? o.giaMua.toStringAsFixed(0) : '');
    _mauHoaCtrl = TextEditingController(text: o?.mauHoa ?? '');
    _viTriCtrl = TextEditingController(text: o?.viTri ?? '');
    _ghiChuCtrl = TextEditingController(text: o?.ghiChu ?? '');
    _ngaySoHuu = o?.ngaySoHuu ?? AppFormatters.formatDateIso(DateTime.now());
    _ngayNoHoa = o?.ngayNoHoa;
    _tinhTrang = o?.tinhTrang ?? AppConstants.orchidStatuses.first;

    if (!_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initCodes());
    }
  }

  Future<void> _initCodes() async {
    final provider = context.read<AppProvider>();
    final nextCode = await provider.generateNextOrchidCode();
    final nextPot = await provider.generateNextPotCode();
    if (!mounted) return;
    setState(() {
      _maCayCtrl.text = nextCode;
      if (_maChauCtrl.text.isEmpty) {
        _maChauCtrl.text = nextPot;
      }
    });
  }

  @override
  void dispose() {
    _maCayCtrl.dispose();
    _tenCayCtrl.dispose();
    _maChauCtrl.dispose();
    _nguonGocCtrl.dispose();
    _giaMuaCtrl.dispose();
    _mauHoaCtrl.dispose();
    _viTriCtrl.dispose();
    _ghiChuCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isOwnershipDate}) async {
    final current = isOwnershipDate ? _ngaySoHuu : _ngayNoHoa;
    final initDt = (current != null && current.isNotEmpty)
        ? (DateTime.tryParse(current) ?? DateTime.now())
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initDt,
      firstDate: DateTime(2005),
      lastDate: DateTime(2100),
      locale: const Locale('vi', 'VN'),
    );
    if (picked != null) {
      setState(() {
        final iso = AppFormatters.formatDateIso(picked);
        if (isOwnershipDate) {
          _ngaySoHuu = iso;
        } else {
          _ngayNoHoa = iso;
        }
      });
    }
  }

  Future<void> _captureImage() async {
    final provider = context.read<AppProvider>();
    final code = _maCayCtrl.text.trim().isEmpty ? 'TEMP' : _maCayCtrl.text.trim();
    final file = await provider.imageService.captureFromCamera(code);
    if (file != null && mounted) {
      setState(() => _pendingImages.add(_PendingImage(file: file, loaiAnh: _selectedImageType)));
    }
  }

  Future<void> _pickGalleryImages() async {
    final provider = context.read<AppProvider>();
    final code = _maCayCtrl.text.trim().isEmpty ? 'TEMP' : _maCayCtrl.text.trim();
    final files = await provider.imageService.pickMultipleFromGallery(code);
    if (files.isNotEmpty && mounted) {
      setState(() {
        for (final f in files) {
          _pendingImages.add(_PendingImage(file: f, loaiAnh: _selectedImageType));
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final provider = context.read<AppProvider>();
      final now = AppFormatters.nowUtcIso();
      final maCay = _maCayCtrl.text.trim().toUpperCase();

      final newImages = <OrchidImage>[];
      for (int i = 0; i < _pendingImages.length; i++) {
        final item = _pendingImages[i];
        newImages.add(
          OrchidImage(
            imageId: _uuid.v4(),
            maCay: maCay,
            loaiAnh: item.loaiAnh,
            isAvatar: !_isEdit && i == 0,
            localPath: item.file.path,
            capturedAt: now,
            updatedAt: now,
          ),
        );
      }

      final orchid = Orchid(
        maCay: maCay,
        tenCay: _tenCayCtrl.text.trim(),
        maChau: _maChauCtrl.text.trim(),
        avatarImageId: widget.existingOrchid?.avatarImageId ??
            (newImages.isNotEmpty ? newImages.first.imageId : null),
        ngaySoHuu: _ngaySoHuu,
        nguonGoc: _nguonGocCtrl.text.trim(),
        giaMua: double.tryParse(_giaMuaCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0,
        mauHoa: _mauHoaCtrl.text.trim(),
        ngayNoHoa: _ngayNoHoa,
        viTri: _viTriCtrl.text.trim(),
        tinhTrang: _tinhTrang,
        ghiChu: _ghiChuCtrl.text.trim(),
        qrCodeValue: widget.existingOrchid?.qrCodeValue ?? maCay,
        createdAt: widget.existingOrchid?.createdAt ?? now,
        updatedAt: now,
        version: widget.existingOrchid?.version ?? 1,
      );

      await provider.saveOrchid(orchid: orchid, newImages: newImages, isEdit: _isEdit);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEdit ? 'Đã cập nhật cây $maCay' : 'Đã thêm cây lan mới $maCay'),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Chỉnh sửa ${widget.existingOrchid!.maCay}' : 'Thêm cây lan mới'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Mã cây (bất biến) & Mã chậu
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _maCayCtrl,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Mã cây (Tự động)',
                      prefixIcon: Icon(Icons.qr_code_2),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _maChauCtrl,
                    decoration: InputDecoration(
                      labelText: 'Mã chậu *',
                      suffixIcon: IconButton(
                        tooltip: 'Tạo mã chậu tự động',
                        icon: const Icon(Icons.autorenew, color: AppTheme.primaryGreen),
                        onPressed: () async {
                          final pot = await context.read<AppProvider>().generateNextPotCode();
                          if (mounted) setState(() => _maChauCtrl.text = pot);
                        },
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập mã chậu' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _tenCayCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên giống lan *',
                hintText: 'VD: Giả Hạc 5 cánh trắng Phú Thọ',
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên cây lan' : null,
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _tinhTrang,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tình trạng'),
                    items: AppConstants.orchidStatuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _tinhTrang = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _mauHoaCtrl,
                    decoration: const InputDecoration(labelText: 'Màu hoa', hintText: 'Trắng, Tím, Vàng...'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _pickDate(isOwnershipDate: true),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Ngày sở hữu',
                        suffixIcon: Icon(Icons.calendar_today, size: 18),
                      ),
                      child: Text(AppFormatters.formatDateDisplay(_ngaySoHuu)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickDate(isOwnershipDate: false),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Ngày nở hoa',
                        suffixIcon: Icon(Icons.event_available, size: 18),
                      ),
                      child: Text(AppFormatters.formatDateDisplay(_ngayNoHoa)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _nguonGocCtrl,
                    decoration: const InputDecoration(labelText: 'Nguồn gốc', hintText: 'Nhà vườn / người tặng'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _giaMuaCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Giá mua (VNĐ)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _viTriCtrl,
              decoration: const InputDecoration(
                labelText: 'Vị trí đặt cây',
                hintText: 'VD: Giàn A - Hàng 2 - Kệ trên',
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _ghiChuCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đặc điểm hoa & chăm sóc',
              ),
            ),
            const SizedBox(height: 16),

            // Khu vực thêm ảnh
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hình ảnh hoa & cây lan',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _selectedImageType,
                      decoration: const InputDecoration(labelText: 'Phân loại ảnh thêm mới'),
                      items: AppConstants.imageCategories
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedImageType = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _captureImage,
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Chụp ảnh'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickGalleryImages,
                            icon: const Icon(Icons.photo_library),
                            label: const Text('Chọn thư viện'),
                          ),
                        ),
                      ],
                    ),
                    if (_pendingImages.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 108,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _pendingImages.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final item = _pendingImages[idx];
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(item.file, width: 100, height: 100, fit: BoxFit.cover),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () => setState(() => _pendingImages.removeAt(idx)),
                                    child: const CircleAvatar(
                                      radius: 12,
                                      backgroundColor: Colors.black54,
                                      child: Icon(Icons.close, size: 15, color: Colors.white),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 2,
                                  left: 2,
                                  right: 2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.loaiAnh,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 10),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Hủy'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_isEdit ? 'Lưu thay đổi' : 'Lưu cây lan'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
