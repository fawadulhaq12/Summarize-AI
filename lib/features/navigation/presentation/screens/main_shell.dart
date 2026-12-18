import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_navigation_rail.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    final isMobile = context.isMobile;
    final isDesktop = context.isDesktop;

    if (isMobile) {
      return Scaffold(
        backgroundColor: AppColors.of(context).background,
        body: navigationShell,
        bottomNavigationBar: AppBottomNav(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => _onTap(index),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      body: Row(
        children: [
          AppNavigationRail(
            currentIndex: navigationShell.currentIndex,
            onDestinationSelected: _onTap,
            isExtended: isDesktop,
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: AppColors.of(context).border,
          ),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }
}
