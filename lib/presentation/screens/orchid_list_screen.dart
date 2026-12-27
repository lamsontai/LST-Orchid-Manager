import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_provider.dart';
import '../widgets/orchid_card.dart';
import 'orchid_detail_screen.dart';
import 'orchid_form_screen.dart';

class OrchidListScreen extends StatefulWidget {
  const OrchidListScreen({super.key});

  @override
  State<OrchidListScreen> createState() => _OrchidListScreenState();
}

class _OrchidListScreenState extends State<OrchidListScreen> {
  bool _isGrid = false;
  String _search = '';
  String _filterStatus = 'Tất cả';
  String _filterColor = 'Tất cả';
  String _sortBy = 'updated_desc'; // updated_desc | date_desc | name_asc

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    final colorsSet = <String>{
      'Tất cả',
      ...provider.orchids.map((o) => o.mauHoa.trim()).where((c) => c.isNotEmpty),
    };
    if (!colorsSet.contains(_filterColor)) {
      _filterColor = 'Tất cả';
    }

    var list = provider.orchids.where((o) {
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final match = o.maCay.toLowerCase().contains(q) ||
            o.tenCay.toLowerCase().contains(q) ||
            o.maChau.toLowerCase().contains(q) ||
            o.viTri.toLowerCase().contains(q);
        if (!match) return false;
      }
      if (_filterStatus != 'Tất cả' && o.tinhTrang != _filterStatus) return false;
      if (_filterColor != 'Tất cả' && o.mauHoa.trim() != _filterColor) return false;
      return true;
    }).toList();

    switch (_sortBy) {
      case 'name_asc':
        list.sort((a, b) => a.tenCay.toLowerCase().compareTo(b.tenCay.toLowerCase()));
        break;
      case 'date_desc':
        list.sort((a, b) => (b.ngaySoHuu ?? '').compareTo(a.ngaySoHuu ?? ''));
        break;
      default:
        list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Danh sách lan (${list.length})'),
        actions: [
          IconButton(
            tooltip: _isGrid ? 'Xem dạng danh sách' : 'Xem dạng lưới ảnh',
            icon: Icon(_isGrid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _isGrid = !_isGrid),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sắp xếp',
            icon: const Icon(Icons.sort),
            onSelected: (v) => setState(() => _sortBy = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'updated_desc', child: Text('Mới cập nhật nhất')),
              PopupMenuItem(value: 'date_desc', child: Text('Ngày sở hữu mới nhất')),
              PopupMenuItem(value: 'name_asc', child: Text('Tên cây (A → Z)')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OrchidFormScreen()),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Tìm theo mã cây, tên cây, mã chậu, vị trí...',
                prefixIcon: Icon(Icons.search, color: AppTheme.primaryGreen),
              ),
              onChanged: (v) => setState(() => _search = v.trim()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _filterStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tình trạng',
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    items: ['Tất cả', ...AppConstants.orchidStatuses]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _filterStatus = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _filterColor,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Màu hoa',
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    items: colorsSet
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _filterColor = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text(
                      'Không có cây lan phù hợp với bộ lọc.',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                : _isGrid
                    ? GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                        itemCount: list.length,
                        itemBuilder: (_, idx) {
                          final orchid = list[idx];
                          return OrchidCard(
                            orchid: orchid,
                            avatar: provider.avatarFor(orchid),
                            isGrid: true,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: orchid.recordId)),
                            ),
                          );
                        },
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: list.length,
                        itemBuilder: (_, idx) {
                          final orchid = list[idx];
                          return OrchidCard(
                            orchid: orchid,
                            avatar: provider.avatarFor(orchid),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: orchid.recordId)),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
