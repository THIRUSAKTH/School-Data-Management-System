import 'package:flutter/material.dart';
import 'package:schoolprojectjan/screens/admin/class_section_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_notice_post_page.dart';
import 'admin_dashboard.dart';

class AdminHome extends StatefulWidget {
  final String schoolId;

  const AdminHome({
    super.key,
    required this.schoolId,
  });

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _currentIndex = 0;

  late final List<Widget> _pages;

  static const Color _primaryColor = Color(0xFF5B45C5);
  static const Color _selectedBackground = Color(0xFFF0EDFF);
  static const Color _inactiveColor = Color(0xFF858398);

  @override
  void initState() {
    super.initState();
    _pages = [
      AdminDashboard(schoolId: widget.schoolId),
      const ClassSectionPage(),
      const AdminNoticePostPage(),
    ];
  }

  void _onTabSelected(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFECEAF4)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF29204D).withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              _buildNavigationItem(
                index: 0,
                icon: Icons.space_dashboard_rounded,
                label: 'Dashboard',
              ),
              _buildNavigationItem(
                index: 1,
                icon: Icons.class_rounded,
                label: 'Classes',
              ),
              _buildNavigationItem(
                index: 2,
                icon: Icons.campaign_rounded,
                label: 'Notices',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigationItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool isSelected = _currentIndex == index;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _onTabSelected(index),
            borderRadius: BorderRadius.circular(18),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
              decoration: BoxDecoration(
                color: isSelected ? _selectedBackground : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: isSelected ? 1.08 : 1,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      icon,
                      size: 23,
                      color: isSelected ? _primaryColor : _inactiveColor,
                    ),
                  ),
                  const SizedBox(height: 5),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.1,
                      fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? _primaryColor : _inactiveColor,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
