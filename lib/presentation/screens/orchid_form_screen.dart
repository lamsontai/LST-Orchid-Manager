import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/code_generator.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid.dart';
import '../../data/models/orchid_image.dart';
import '../../providers/app_provider.dart';
import '../../services/cost_engine.dart';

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

  late TextEditingController _prefixCtrl;
  late TextEditingController _maCayNumCtrl;
  late TextEditingController _tenCayCtrl;
  late TextEditingController _maChauNumCtrl;
  late TextEditingController _nguonGocCtrl;
  late TextEditingController _giaMuaCtrl;
  late TextEditingController _potCostCtrl;
  late TextEditingController _hookCostCtrl;
  late TextEditingController _propChildCountCtrl;
  late TextEditingController _mauHoaCtrl;
  late TextEditingController _viTriCtrl;
  late TextEditingController _ghiChuCtrl;

  String? _ngaySoHuu;
  String? _ngayNoHoa;
  String _tinhTrang = AppConstants.orchidStatuses.first;
  String _selectedImageType = AppConstants.imageCategories.first;
  String? _selectedParentId;
  bool _allocateFromParent = false;
  String? _propagationDate;
  String? _autoFillNotice;

  final List<_PendingImage> _pendingImages = [];
  bool _isSaving = false;

  bool get _isEdit => widget.existingOrchid != null;

  bool get _alreadyAllocatedFromParent =>
      _isEdit &&
      widget.existingOrchid?.propagationBatchId != null &&
      widget.existingOrchid!.propagationBatchId!.isNotEmpty;

  /// Mã cây đầy đủ định dạng 3 tiền tố - 6 chữ số (VD: HDP-000001)
  String get _formattedMaCay =>
      CodeGenerator.formatOrchidCode(_prefixCtrl.text, _maCayNumCtrl.text);

  /// Mã chậu đầy đủ định dạng CH- + 6 chữ số (VD: CH-000001)
  String get _formattedMaChau => CodeGenerator.formatPotCode(_maChauNumCtrl.text);

  @override
  void initState() {
    super.initState();
    final o = widget.existingOrchid;
    final initialPrefix = o != null
        ? CodeGenerator.extractPrefix(o.maCay)
        : AppConstants.defaultOrchidPrefix;
    final initialOrchidNum = o != null
        ? CodeGenerator.extractOrchidSequence(o.maCay).toString()
        : '';
    final initialPotNum = o != null
        ? CodeGenerator.extractPotSequence(o.maChau).toString()
        : '';

    _prefixCtrl = TextEditingController(text: initialPrefix);
    _maCayNumCtrl = TextEditingController(text: initialOrchidNum == '0' ? '' : initialOrchidNum);
    _tenCayCtrl = TextEditingController(text: o?.tenCay ?? '');
    _maChauNumCtrl = TextEditingController(text: initialPotNum == '0' ? '' : initialPotNum);
    _nguonGocCtrl = TextEditingController(text: o?.nguonGoc ?? '');
    _giaMuaCtrl = TextEditingController(
      text: o != null && o.giaMua > 0 ? o.giaMua.toStringAsFixed(0) : '',
    );
    _potCostCtrl = TextEditingController(
      text: o != null && o.initialPotCost > 0 ? o.initialPotCost.toStringAsFixed(0) : '',
    );
    _hookCostCtrl = TextEditingController(
      text: o != null && o.initialHookCost > 0 ? o.initialHookCost.toStringAsFixed(0) : '',
    );
    _propChildCountCtrl = TextEditingController(text: '1');
    _mauHoaCtrl = TextEditingController(text: o?.mauHoa ?? '');
    _viTriCtrl = TextEditingController(text: o?.viTri ?? '');
    _ghiChuCtrl = TextEditingController(text: o?.ghiChu ?? '');
    _ngaySoHuu = o?.ngaySoHuu ?? AppFormatters.formatDateIso(DateTime.now());
    _ngayNoHoa = o?.ngayNoHoa;
    _tinhTrang = o?.tinhTrang ?? AppConstants.orchidStatuses.first;
    _selectedParentId = o?.parentId;
    _propagationDate = o?.propagationDate ?? AppFormatters.formatDateIso(DateTime.now());

    if (!_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initNewCodes());
    }
  }

  Future<void> _initNewCodes() async {
    final provider = context.read<AppProvider>();
    final usedPrefixes = CodeGenerator.extractAllPrefixes(provider.orchids.map((o) => o.maCay));
    final startPrefix = usedPrefixes.isNotEmpty ? usedPrefixes.first : AppConstants.defaultOrchidPrefix;
    final nextOrchidNum = await provider.generateNextOrchidNumber(prefix: startPrefix);
    final previewMaCay = CodeGenerator.formatOrchidCode(startPrefix, nextOrchidNum.toString());
    final nextPotNum = await provider.generateNextPotNumber(forMaCay: previewMaCay);
    if (!mounted) return;
    setState(() {
      _prefixCtrl.text = startPrefix;
      _maCayNumCtrl.text = nextOrchidNum.toString();
      _maChauNumCtrl.text = nextPotNum.toString();
      _autoFillNotice = null;
    });
  }

  /// Khi nhập mã cây (tiền tố + số), nếu mã cây đã có trong hệ thống thì tự động load Tên giống lan & Màu hoa
  Future<void> _tryAutoFillFromCode({bool updatePotNumber = false}) async {
    final numVal = int.tryParse(_maCayNumCtrl.text.trim());
    if (numVal == null || numVal <= 0 || _prefixCtrl.text.trim().isEmpty) {
      if (_autoFillNotice != null) {
        setState(() => _autoFillNotice = null);
      }
      return;
    }

    final provider = context.read<AppProvider>();
    final code = _formattedMaCay;
    final matches = provider.orchids.where((o) {
      if (_isEdit && o.recordId == widget.existingOrchid!.recordId) return false;
      return o.maCay.trim().toUpperCase() == code;
    }).toList();

    if (matches.isNotEmpty) {
      final sample = matches.first;
      int? nextPotNum;
      if (updatePotNumber && !_isEdit) {
        nextPotNum = await provider.generateNextPotNumber(forMaCay: code);
      }
      if (!mounted) return;
      setState(() {
        if (sample.tenCay.trim().isNotEmpty) {
          _tenCayCtrl.text = sample.tenCay;
        }
        if (sample.mauHoa.trim().isNotEmpty) {
          _mauHoaCtrl.text = sample.mauHoa;
        }
        if (nextPotNum != null) {
          _maChauNumCtrl.text = nextPotNum.toString();
        }
        _autoFillNotice = 'Đã tìm thấy $code → Tự động tải tên giống & màu hoa';
      });
    } else {
      if (_autoFillNotice != null && mounted) {
        setState(() => _autoFillNotice = null);
      }
    }
  }

  Future<void> _regenerateCodeForPrefix(String rawPrefix) async {
    final norm = CodeGenerator.normalizePrefix(rawPrefix);
    final provider = context.read<AppProvider>();
    final nextOrchidNum = await provider.generateNextOrchidNumber(prefix: norm);
    final previewMaCay = CodeGenerator.formatOrchidCode(norm, nextOrchidNum.toString());
    final nextPotNum = await provider.generateNextPotNumber(forMaCay: previewMaCay);
    if (!mounted) return;
    setState(() {
      _maCayNumCtrl.text = nextOrchidNum.toString();
      if (!_isEdit) {
        _maChauNumCtrl.text = nextPotNum.toString();
      }
      _autoFillNotice = null;
    });
  }

  Future<void> _regeneratePotNumberForCurrentCode() async {
    final provider = context.read<AppProvider>();
    final nextPotNum = await provider.generateNextPotNumber(forMaCay: _formattedMaCay);
    if (!mounted) return;
    setState(() => _maChauNumCtrl.text = nextPotNum.toString());
  }

  @override
  void dispose() {
    _prefixCtrl.dispose();
    _maCayNumCtrl.dispose();
    _tenCayCtrl.dispose();
    _maChauNumCtrl.dispose();
    _nguonGocCtrl.dispose();
    _giaMuaCtrl.dispose();
    _potCostCtrl.dispose();
    _hookCostCtrl.dispose();
    _propChildCountCtrl.dispose();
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

  /// Mở danh sách mã cây đã có để dùng lại khi thêm chậu cùng loại cây
  Future<void> _showExistingCodePicker() async {
    final provider = context.read<AppProvider>();
    final codes = provider.existingOrchidCodes;
    if (codes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có mã cây nào trong hệ thống để chọn lại.')),
      );
      return;
    }

    String query = '';
    final selectedCode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = codes.where((c) {
            if (query.isEmpty) return true;
            final sample = provider.findFirstByCode(c);
            final q = query.toLowerCase();
            return c.toLowerCase().contains(q) ||
                (sample?.tenCay.toLowerCase().contains(q) ?? false);
          }).toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 14,
                right: 14,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
              ),
              child: SizedBox(
                height: 420,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chọn mã cây đã có (thêm chậu cùng loại)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Tìm theo mã cây hoặc tên giống...',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setModalState(() => query = v.trim()),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, idx) {
                          final code = filtered[idx];
                          final sample = provider.findFirstByCode(code);
                          final potCount = provider.potsWithSameCode(code).length;
                          return ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppTheme.lightGreenSurface,
                              child: Icon(Icons.qr_code_2, color: AppTheme.primaryGreen, size: 20),
                            ),
                            title: Text(code, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              '${sample?.tenCay ?? ""} • Hiện có $potCount chậu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => Navigator.pop(ctx, code),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (selectedCode != null && mounted) {
      final sample = provider.findFirstByCode(selectedCode);
      final nextPotNum = await provider.generateNextPotNumber(forMaCay: selectedCode);
      final seqNum = CodeGenerator.extractOrchidSequence(selectedCode);
      if (!mounted) return;
      setState(() {
        _prefixCtrl.text = CodeGenerator.extractPrefix(selectedCode);
        _maCayNumCtrl.text = seqNum > 0 ? seqNum.toString() : '1';
        if (!_isEdit) {
          _maChauNumCtrl.text = nextPotNum.toString();
        }
        if (sample != null) {
          _tenCayCtrl.text = sample.tenCay;
          _mauHoaCtrl.text = sample.mauHoa;
        }
        _autoFillNotice = 'Đã chọn $selectedCode → Tự động tải tên giống & màu hoa';
      });
    }
  }

  /// Mở hộp thoại chọn Cây mẹ (mối quan hệ cha - con) và TỰ ĐỘNG bật phân bổ giá vốn
  Future<void> _showParentPicker() async {
    final provider = context.read<AppProvider>();
    final selfId = widget.existingOrchid?.recordId;
    final candidates = provider.orchids.where((o) => o.recordId != selfId).toList();

    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có cây lan khác trong hệ thống để chọn làm cây mẹ.')),
      );
      return;
    }

    String query = '';
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = candidates.where((o) {
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return o.maCay.toLowerCase().contains(q) ||
                o.tenCay.toLowerCase().contains(q) ||
                o.maChau.toLowerCase().contains(q);
          }).toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 14,
                right: 14,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
              ),
              child: SizedBox(
                height: 440,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Chọn cây mẹ (Cây này là con của)',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, '__CLEAR__'),
                          child: const Text('Bỏ chọn'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Tìm theo mã cây, tên giống, mã chậu...',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setModalState(() => query = v.trim()),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, idx) {
                          final item = filtered[idx];
                          final isSelected = item.recordId == _selectedParentId;
                          final remCost = provider.remainingBaseCostForOrchid(item.recordId);
                          return ListTile(
                            leading: Icon(
                              isSelected ? Icons.check_circle : Icons.account_tree_outlined,
                              color: isSelected ? AppTheme.primaryGreen : AppTheme.textMuted,
                            ),
                            title: Text('${item.maCay} • Chậu ${item.maChau}',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '${item.tenCay} • Vốn còn: ${AppFormatters.formatVnd(remCost)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => Navigator.pop(ctx, item.recordId),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (chosen != null && mounted) {
      setState(() {
        if (chosen == '__CLEAR__') {
          _selectedParentId = null;
          _allocateFromParent = false;
        } else {
          _selectedParentId = chosen;
          // Tự động bật phân bổ giá vốn từ cây mẹ khi chọn cây mẹ (nếu chưa từng phân bổ)
          if (!_alreadyAllocatedFromParent) {
            _allocateFromParent = true;
            _giaMuaCtrl.clear();
          }
          // Gợi ý điền tên giống & màu hoa từ cây mẹ nếu đang trống
          final parent = provider.findOrchidById(chosen);
          if (parent != null) {
            if (_tenCayCtrl.text.trim().isEmpty) _tenCayCtrl.text = parent.tenCay;
            if (_mauHoaCtrl.text.trim().isEmpty) _mauHoaCtrl.text = parent.mauHoa;
          }
        }
      });
    }
  }

  Future<void> _captureImage() async {
    final provider = context.read<AppProvider>();
    final code = _formattedMaCay;
    final file = await provider.imageService.captureFromCamera(code);
    if (file != null && mounted) {
      setState(() => _pendingImages.add(_PendingImage(file: file, loaiAnh: _selectedImageType)));
    }
  }

  Future<void> _pickGalleryImages() async {
    final provider = context.read<AppProvider>();
    final code = _formattedMaCay;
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
      final maCay = _formattedMaCay;
      final maChau = _formattedMaChau;

      // Kiểm tra duy nhất cặp (Mã cây, Mã chậu)
      final isDup = await provider.isDuplicateCodeAndPot(
        maCay,
        maChau,
        excludeRecordId: widget.existingOrchid?.recordId,
      );
      if (isDup) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cặp $maCay và chậu $maChau đã tồn tại! Vui lòng đổi số Mã chậu khác.'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
        return;
      }

      final recordId = widget.existingOrchid?.recordId ?? _uuid.v4();
      final qrValue = CodeGenerator.buildUniqueQrValue(maCay, maChau);

      final newImages = <OrchidImage>[];
      for (int i = 0; i < _pendingImages.length; i++) {
        final item = _pendingImages[i];
        newImages.add(
          OrchidImage(
            imageId: _uuid.v4(),
            orchidId: recordId,
            maCay: maCay,
            loaiAnh: item.loaiAnh,
            isAvatar: !_isEdit && i == 0,
            localPath: item.file.path,
            capturedAt: now,
            updatedAt: now,
          ),
        );
      }

      final potCost = double.tryParse(_potCostCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
      final hookCost = double.tryParse(_hookCostCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
      final shouldAlloc = !_alreadyAllocatedFromParent && _allocateFromParent && _selectedParentId != null;
      final buyCost = (shouldAlloc || _alreadyAllocatedFromParent)
          ? 0.0
          : (double.tryParse(_giaMuaCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0);
      final propCount = int.tryParse(_propChildCountCtrl.text.trim()) ?? 1;

      final orchid = Orchid(
        recordId: recordId,
        maCay: maCay,
        tenCay: _tenCayCtrl.text.trim(),
        maChau: maChau,
        avatarImageId: widget.existingOrchid?.avatarImageId ??
            (newImages.isNotEmpty ? newImages.first.imageId : null),
        ngaySoHuu: _ngaySoHuu,
        nguonGoc: _nguonGocCtrl.text.trim(),
        giaMua: buyCost,
        mauHoa: _mauHoaCtrl.text.trim(),
        ngayNoHoa: _ngayNoHoa,
        viTri: _viTriCtrl.text.trim(),
        tinhTrang: _tinhTrang,
        ghiChu: _ghiChuCtrl.text.trim(),
        qrCodeValue: qrValue,
        parentId: _selectedParentId,
        initialPotCost: potCost,
        initialHookCost: hookCost,
        allocatedParentCost: widget.existingOrchid?.allocatedParentCost ?? 0,
        propagationDate: (_selectedParentId != null)
            ? _propagationDate
            : widget.existingOrchid?.propagationDate,
        propagationBatchId: widget.existingOrchid?.propagationBatchId,
        createdAt: widget.existingOrchid?.createdAt ?? now,
        updatedAt: now,
        version: widget.existingOrchid?.version ?? 1,
      );

      await provider.saveOrchid(
        orchid: orchid,
        newImages: newImages,
        isEdit: _isEdit,
        allocateFromParent: shouldAlloc,
        propagationChildCount: propCount < 1 ? 1 : propCount,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            shouldAlloc
                ? 'Đã lưu $maCay ($maChau) và tự động phân bổ giá vốn từ cây mẹ!'
                : (_isEdit ? 'Đã cập nhật đầy đủ thông tin $maCay ($maChau)' : 'Đã thêm $maCay ($maChau)'),
          ),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Widget Autocomplete tái sử dụng cho Tên giống lan & Màu hoa (gợi ý từ dữ liệu đã có hoặc nhập mới)
  Widget _buildAutocompleteField({
    required TextEditingController controller,
    required List<String> suggestions,
    required String label,
    String? hint,
    String? Function(String?)? validator,
  }) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (textEditingValue) {
        final q = textEditingValue.text.trim().toLowerCase();
        if (suggestions.isEmpty) return const Iterable<String>.empty();
        if (q.isEmpty) return suggestions;
        return suggestions.where((opt) => opt.toLowerCase().contains(q));
      },
      onSelected: (selected) {
        controller.text = selected;
      },
      fieldViewBuilder: (ctx, textCtrl, focusNode, onFieldSubmitted) {
        if (textCtrl.text != controller.text) {
          textCtrl.value = TextEditingValue(
            text: controller.text,
            selection: TextSelection.collapsed(offset: controller.text.length),
          );
        }
        return TextFormField(
          controller: textCtrl,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            suffixIcon: suggestions.isNotEmpty
                ? const Icon(Icons.arrow_drop_down, color: AppTheme.textMuted)
                : null,
          ),
          onChanged: (v) => controller.text = v,
          validator: validator,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final prefixList = provider.prefixSuggestions;
    final parentOrchid = provider.findOrchidById(_selectedParentId);
    final existingImages = _isEdit ? provider.imagesFor(widget.existingOrchid!.recordId) : <OrchidImage>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Chỉnh sửa ${widget.existingOrchid!.maCay}' : 'Thêm cây lan mới'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Khu vực Định danh: Cho phép chỉnh sửa đầy đủ cả ở màn hình Thêm mới và Chỉnh sửa
            Card(
              color: AppTheme.lightGreenSurface.withOpacity(0.55),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Định danh cây & chậu (Nhập số gọn, tự lưu đủ 6 chữ số)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.primaryGreen),
                    ),
                    const SizedBox(height: 10),
                    Autocomplete<String>(
                      initialValue: TextEditingValue(text: _prefixCtrl.text),
                      optionsBuilder: (val) {
                        final q = val.text.trim().toUpperCase();
                        if (q.isEmpty) return prefixList;
                        return prefixList.where((p) {
                          final hint = (AppConstants.defaultPrefixHints[p] ?? '').toUpperCase();
                          return p.contains(q) || hint.contains(q);
                        });
                      },
                      displayStringForOption: (opt) => opt,
                      optionsViewBuilder: (ctx, onSelected, options) {
                        return Align(
                          alignment: Alignment.topLeft,
                          child: Material(
                            elevation: 4,
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: MediaQuery.of(ctx).size.width - 56,
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                itemCount: options.length,
                                itemBuilder: (_, idx) {
                                  final opt = options.elementAt(idx);
                                  final hint = AppConstants.defaultPrefixHints[opt];
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      hint != null ? '$opt — $hint' : opt,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    onTap: () => onSelected(opt),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                      onSelected: (selected) {
                        _prefixCtrl.text = selected;
                        if (!_isEdit) {
                          _regenerateCodeForPrefix(selected);
                        } else {
                          setState(() {});
                          _tryAutoFillFromCode(updatePotNumber: false);
                        }
                      },
                      fieldViewBuilder: (ctx, textCtrl, focusNode, onFieldSubmitted) {
                        if (textCtrl.text != _prefixCtrl.text) {
                          textCtrl.value = TextEditingValue(
                            text: _prefixCtrl.text,
                            selection: TextSelection.collapsed(offset: _prefixCtrl.text.length),
                          );
                        }
                        return TextFormField(
                          controller: textCtrl,
                          focusNode: focusNode,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: 3,
                          decoration: const InputDecoration(
                            labelText: 'Tiền tố giống (3 ký tự: HDP, DRO...)',
                            hintText: 'Nhập 3 ký tự hoặc chọn gợi ý',
                            counterText: '',
                            prefixIcon: Icon(Icons.tag, color: AppTheme.primaryGreen),
                          ),
                          onChanged: (v) {
                            final upper = v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
                            _prefixCtrl.text = upper;
                            if (upper.isNotEmpty && !_isEdit) {
                              _regenerateCodeForPrefix(upper);
                            } else {
                              setState(() {});
                              _tryAutoFillFromCode(updatePotNumber: false);
                            }
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        // Khung nhập Mã cây: chỉ nhập số thứ tự; tự động load Tên giống & Màu hoa nếu mã đã có
                        Expanded(
                          flex: 6,
                          child: TextFormField(
                            controller: _maCayNumCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              labelText: 'Số mã cây *',
                              hintText: 'VD: 1, 2...',
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Chọn mã cây đã có',
                                    icon: const Icon(Icons.list_alt, color: AppTheme.primaryGreen, size: 20),
                                    onPressed: _showExistingCodePicker,
                                  ),
                                  IconButton(
                                    tooltip: 'Tải số mã cây tiếp theo',
                                    icon: const Icon(Icons.autorenew, color: AppTheme.primaryGreen, size: 20),
                                    onPressed: () => _regenerateCodeForPrefix(_prefixCtrl.text),
                                  ),
                                ],
                              ),
                            ),
                            onChanged: (_) {
                              setState(() {});
                              _tryAutoFillFromCode(updatePotNumber: !_isEdit);
                            },
                            validator: (v) {
                              final numVal = int.tryParse((v ?? '').trim());
                              if (numVal == null || numVal <= 0) return 'Nhập số > 0';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Khung nhập Mã chậu: chỉ nhập số thứ tự
                        Expanded(
                          flex: 4,
                          child: TextFormField(
                            controller: _maChauNumCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              labelText: 'Số mã chậu *',
                              hintText: 'VD: 1, 2...',
                              suffixIcon: IconButton(
                                tooltip: 'Tải số chậu tiếp theo của mã cây này',
                                icon: const Icon(Icons.autorenew, color: AppTheme.primaryGreen, size: 20),
                                onPressed: _regeneratePotNumberForCurrentCode,
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final numVal = int.tryParse((v ?? '').trim());
                              if (numVal == null || numVal <= 0) return 'Nhập số > 0';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Định dạng lưu: $_formattedMaCay  •  $_formattedMaChau',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                          if (_autoFillNotice != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              _autoFillNotice!,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF00796B)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Tên giống lan (Autocomplete gợi ý hoặc nhập mới)
            _buildAutocompleteField(
              controller: _tenCayCtrl,
              suggestions: provider.existingVarieties,
              label: 'Tên giống lan *',
              hint: 'Chọn từ giống đã có hoặc nhập giống mới',
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên giống lan' : null,
            ),
            const SizedBox(height: 12),

            // Tình trạng & Màu hoa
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
                  child: _buildAutocompleteField(
                    controller: _mauHoaCtrl,
                    suggestions: provider.existingFlowerColors,
                    label: 'Màu hoa',
                    hint: 'Trắng, Tím, Vàng...',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Mối quan hệ: Cây này là con của cây nào (nếu có)
            InkWell(
              onTap: _showParentPicker,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Mối quan hệ (Cây mẹ / Cây gốc nếu có)',
                  prefixIcon: const Icon(Icons.account_tree_outlined, color: AppTheme.primaryGreen),
                  suffixIcon: _selectedParentId != null
                      ? IconButton(
                          tooltip: 'Bỏ chọn cây mẹ',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _selectedParentId = null;
                            _allocateFromParent = false;
                          }),
                        )
                      : const Icon(Icons.chevron_right),
                ),
                child: Text(
                  parentOrchid != null
                      ? '${parentOrchid.maCay} (${parentOrchid.maChau}) - ${parentOrchid.tenCay}'
                      : 'Không có (Cây gốc độc lập)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: parentOrchid != null ? AppTheme.textDark : AppTheme.textMuted,
                    fontWeight: parentOrchid != null ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Khối phân bổ giá vốn từ cây mẹ (tự bật ngay khi chọn cây mẹ)
            if (parentOrchid != null) ...[
              Card(
                color: AppTheme.lightGreenSurface.withOpacity(0.6),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_alreadyAllocatedFromParent) ...[
                        Text(
                          'Đã phân bổ vốn từ cây mẹ: ${AppFormatters.formatVnd(widget.existingOrchid!.allocatedParentCost)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () async {
                            final init = DateTime.tryParse(_propagationDate ?? '') ?? DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: init,
                              firstDate: DateTime(2015),
                              lastDate: DateTime(2100),
                              locale: const Locale('vi', 'VN'),
                            );
                            if (picked != null) {
                              setState(() => _propagationDate = AppFormatters.formatDateIso(picked));
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Ngày tách cây con',
                              suffixIcon: Icon(Icons.calendar_today, size: 18),
                            ),
                            child: Text(AppFormatters.formatDateDisplay(_propagationDate)),
                          ),
                        ),
                      ] else ...[
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Tự động phân bổ giá vốn từ cây mẹ',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: const Text(
                            'Chia đều vốn còn lại của cây mẹ cho (1 mẹ + số cây con)',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          value: _allocateFromParent,
                          onChanged: (v) => setState(() {
                            _allocateFromParent = v;
                            if (v) _giaMuaCtrl.clear();
                          }),
                        ),
                        if (_allocateFromParent) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final init = DateTime.tryParse(_propagationDate ?? '') ?? DateTime.now();
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: init,
                                      firstDate: DateTime(2015),
                                      lastDate: DateTime(2100),
                                      locale: const Locale('vi', 'VN'),
                                    );
                                    if (picked != null) {
                                      setState(() => _propagationDate = AppFormatters.formatDateIso(picked));
                                    }
                                  },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(labelText: 'Ngày tách cây con'),
                                    child: Text(AppFormatters.formatDateDisplay(_propagationDate)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _propChildCountCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  decoration: const InputDecoration(labelText: 'Số cây con đợt tách'),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Builder(
                            builder: (_) {
                              final parentRem = provider.remainingBaseCostForOrchid(parentOrchid.recordId);
                              final cnt = int.tryParse(_propChildCountCtrl.text.trim()) ?? 1;
                              final alloc = CostEngine.calculatePropagationAllocation(
                                parentRemainingBefore: parentRem,
                                childCount: cnt < 1 ? 1 : cnt,
                              );
                              return Text(
                                'Vốn còn lại cây mẹ: ${AppFormatters.formatVnd(parentRem)} → '
                                'Cây con nhận: ${AppFormatters.formatVnd(alloc.allocatedPerChild)} '
                                '(Mẹ còn lại: ${AppFormatters.formatVnd(parentRem - alloc.allocatedPerChild)})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryGreen,
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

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
                    enabled: !(_allocateFromParent && parentOrchid != null) && !_alreadyAllocatedFromParent,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tiền mua cây (VNĐ)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _potCostCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tiền chậu ban đầu (VNĐ)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _hookCostCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tiền móc treo ban đầu (VNĐ)'),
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

            // Khu vực hình ảnh (hiển thị cả ảnh đang có khi chỉnh sửa + ảnh thêm mới)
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
                    if (_isEdit && existingImages.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Ảnh hiện có (${existingImages.length}):',
                          style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 94,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: existingImages.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final img = existingImages[idx];
                            final exists = img.localPath != null && File(img.localPath!).existsSync();
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: exists
                                      ? Image.file(File(img.localPath!), width: 88, height: 88, fit: BoxFit.cover)
                                      : Container(
                                          width: 88,
                                          height: 88,
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.image),
                                        ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () => provider.deleteImage(img),
                                    child: const CircleAvatar(
                                      radius: 11,
                                      backgroundColor: Colors.black54,
                                      child: Icon(Icons.close, size: 14, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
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
