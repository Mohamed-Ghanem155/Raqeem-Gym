import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/locker.dart';
import '../widgets/rent_locker_dialog.dart';
import '../widgets/locker_details_dialog.dart';
import '../widgets/add_locker_dialog.dart';

class LockersPage extends StatefulWidget {
  const LockersPage({super.key});

  @override
  State<LockersPage> createState() => _LockersPageState();
}

class _LockersPageState extends State<LockersPage> {
  String _selectedSection = 'الكل';
  String _selectedStatus = 'الكل';
  String _searchQuery = '';

  List<Locker> _lockers = [];
  Map<String, int> _stats = {'total': 0, 'available': 0, 'rented': 0, 'expired': 0, 'maintenance': 0};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final service = sl<LockerService>();
    final lockers = await service.getAllLockers(
      section: _selectedSection == 'الكل' ? null : _selectedSection,
      statusFilter: _selectedStatus == 'الكل' ? null : _selectedStatus,
    );
    final stats = await service.getStats();

    if (mounted) {
      setState(() {
        _lockers = lockers;
        _stats = stats;
        _isLoading = false;
      });
    }
  }

  List<Locker> get _filteredLockers {
    if (_searchQuery.trim().isEmpty) return _lockers;
    final q = _searchQuery.trim().toLowerCase();
    return _lockers.where((l) {
      final numMatch = l.lockerNumber.toLowerCase().contains(q);
      final memberMatch = (l.currentMemberName ?? '').toLowerCase().contains(q);
      final phoneMatch = (l.currentMemberPhone ?? '').contains(q);
      return numMatch || memberMatch || phoneMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            CustomHeaderWidget(
              title: 'إدارة الخزائن والدواليب 🔑',
              subtitle: 'متابعة حجز الدواليب وتأمين المفاتيح وإشعارات التجديد التلقائية',
              actions: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('إضافة دولاب جديد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AddLockerDialog(onAdded: _loadData),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Top Stats Summary
            LayoutBuilder(
              builder: (context, constraints) {
                final cards = [
                  _buildStatCard('إجمالي الدواليب', '${_stats['total']}', Colors.indigo, Icons.grid_view),
                  _buildStatCard('متاحة للحجز', '${_stats['available']}', Colors.green, Icons.check_circle_outline),
                  _buildStatCard('مؤجرة حالياً', '${_stats['rented']}', Colors.blue, Icons.vpn_key),
                  _buildStatCard('اشتراكات منتهية', '${_stats['expired']}', Colors.red, Icons.warning_amber),
                  _buildStatCard('في الصيانة', '${_stats['maintenance']}', Colors.orange, Icons.build),
                ];

                // موبايل: كارتين في الصف بدل 5 مضغوطين
                if (constraints.maxWidth < 900) {
                  final cardWidth = (constraints.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < cards.length; i++)
                        SizedBox(
                          width: i == cards.length - 1 ? constraints.maxWidth : cardWidth,
                          child: cards[i],
                        ),
                    ],
                  );
                }

                return Row(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: cards[i]),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // Filters Bar
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final searchField = TextField(
                    decoration: const InputDecoration(
                      hintText: 'بحث برقم الدولاب أو اسم المشترك...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  );

                  final sectionDropdown = DropdownButton<String>(
                    value: _selectedSection,
                    underline: const SizedBox(),
                    items: ['الكل', 'صالة رجال', 'صالة سيدات', 'قسم VIP', 'عام'].map((sec) {
                      return DropdownMenuItem(value: sec, child: Text('القسم: $sec'));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedSection = val);
                        _loadData();
                      }
                    },
                  );

                  final statusChips = <Widget>[
                    _buildStatusFilterChip('الكل'),
                    const SizedBox(width: 6),
                    _buildStatusFilterChip('متاح'),
                    const SizedBox(width: 6),
                    _buildStatusFilterChip('محجوز'),
                    const SizedBox(width: 6),
                    _buildStatusFilterChip('منتهي'),
                    const SizedBox(width: 6),
                    _buildStatusFilterChip('صيانة'),
                  ];

                  // موبايل: البحث فوق والفلاتر في صف قابل للتمرير أفقياً
                  if (constraints.maxWidth < 900) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              sectionDropdown,
                              const SizedBox(width: 16),
                              ...statusChips,
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(flex: 2, child: searchField),
                      const SizedBox(width: 16),
                      sectionDropdown,
                      const SizedBox(width: 16),
                      ...statusChips,
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 18),

            // Lockers Grid
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredLockers.isEmpty
                      ? const Center(
                          child: Text(
                            'لا توجد دواليب مطابقة للبحث أو التصفية الحالية',
                            style: TextStyle(color: Colors.grey, fontSize: 16),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, gridConstraints) {
                            // موبايل: دولابين في الصف
                            final columns = gridConstraints.maxWidth < 600
                                ? 2
                                : (gridConstraints.maxWidth < 1000 ? 3 : 5);
                            return GridView.builder(
                              gridDelegate: gridConstraints.maxWidth < 600
                                  ? const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisExtent: 178,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                    )
                                  : SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      childAspectRatio: 1.15,
                                      crossAxisSpacing: 14,
                                      mainAxisSpacing: 14,
                                    ),
                              itemCount: _filteredLockers.length,
                              itemBuilder: (context, index) {
                                final locker = _filteredLockers[index];
                                return _buildLockerCard(locker);
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.15)),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
                  Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusFilterChip(String status) {
    final isSelected = _selectedStatus == status;
    return InkWell(
      onTap: () {
        setState(() => _selectedStatus = status);
        _loadData();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentColor : Colors.grey.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          status,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildLockerCard(Locker locker) {
    Color cardColor;
    Color accentColor;
    String statusLabel;
    IconData statusIcon;

    if (locker.isMaintenance) {
      cardColor = Colors.orange.shade50;
      accentColor = Colors.orange.shade700;
      statusLabel = 'صيانة';
      statusIcon = Icons.build_circle_outlined;
    } else if (locker.isExpired) {
      cardColor = Colors.red.shade50;
      accentColor = Colors.red.shade700;
      statusLabel = 'منتهي!';
      statusIcon = Icons.error_outline;
    } else if (locker.isRented) {
      cardColor = Colors.blue.shade50;
      accentColor = Colors.blue.shade700;
      statusLabel = 'محجوز';
      statusIcon = Icons.lock;
    } else {
      cardColor = Colors.green.shade50;
      accentColor = Colors.green.shade700;
      statusLabel = 'متاح';
      statusIcon = Icons.lock_open;
    }

    return InkWell(
      onTap: () {
        if (locker.isAvailable) {
          showDialog(
            context: context,
            builder: (_) => RentLockerDialog(locker: locker, onRented: _loadData),
          );
        } else {
          showDialog(
            context: context,
            builder: (_) => LockerDetailsDialog(locker: locker, onUpdated: _loadData),
          );
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 13, color: accentColor),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accentColor),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Text(
                    locker.section,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ),
              ],
            ),

            // Locker Number (Big & bold)
            Center(
              child: Text(
                locker.lockerNumber,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: accentColor,
                  letterSpacing: 1.2,
                ),
              ),
            ),

            // Bottom Tenant info or "حجز سريع"
            if (locker.isRented) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  children: [
                    Text(
                      locker.currentMemberName ?? 'مشترك',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      locker.isExpired ? 'انتهت الفترة!' : 'متبقي ${locker.daysRemaining} يوم',
                      style: TextStyle(
                        fontSize: 10,
                        color: locker.isExpired ? Colors.red : Colors.green.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: 14, color: Colors.green),
                    SizedBox(width: 4),
                    Text(
                      'حجز الآن',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
