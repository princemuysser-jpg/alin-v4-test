import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_scope.dart';
import '../core/alin_theme.dart';
import 'account_screen.dart';
import 'cart_screen.dart';
import 'favorites_screen.dart';
import 'notifications_screen.dart';
import 'store_screen.dart';
import 'tracking_screen.dart';
import '../core/alin_brand.dart';
import '../widgets/alin_icons.dart';
import '../widgets/support_sheet.dart';

class HomeShell extends StatefulWidget {
  final Future<void> Function()? onStoreReady;
  const HomeShell({super.key, this.onStoreReady});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int index = 0;
  DateTime? _lastResume;

  static const pages = [
    StoreScreen(),
    FavoritesScreen(),
    TrackingScreen(),
    AccountScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.onStoreReady != null) {
        unawaited(widget.onStoreReady!());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppScope.of(context).appActive = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      final now = DateTime.now();
      if (_lastResume == null || now.difference(_lastResume!) > const Duration(seconds: 10)) {
        _lastResume = now;
        final c = AppScope.of(context);
        if (c.lastCatalogRefresh == null || now.difference(c.lastCatalogRefresh!) > const Duration(minutes: 5)) {
          c.refreshCatalog();
        } else {
          c.refreshNotifications();
        }
        c.restoreStudent();
        c.touchStudent();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final roomy = width >= 700;
    final unread = c.unreadNotificationCount;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final greeting = c.student == null
        ? c.tr('هلا بيك يا بطل', ku: 'بەخێربێیت', en: 'Welcome')
        : c.tr('هلا ${c.student!.name.split(' ').first}', ku: 'بەخێربێیت ${c.student!.name}', en: 'Hi ${c.student!.name}');

    Widget header() => Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0B2A6B) : AlinTheme.blue,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              PositionedDirectional(
                end: -40,
                top: -50,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: const BoxDecoration(color: AlinTheme.blueBright, shape: BoxShape.circle),
                ),
              ),
              PositionedDirectional(
                end: 70,
                top: 30,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: AlinTheme.cyan.withValues(alpha: .28), shape: BoxShape.circle),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(roomy ? 24 : 16, 10, roomy ? 24 : 16, 18),
                  child: Row(
                    children: [
                      Container(
                        width: roomy ? 50 : 44,
                        height: roomy ? 50 : 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                        child: Image.asset(AlinBrand.icon, fit: BoxFit.contain),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => index = 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                greeting,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: Color(0xFFA9C8FF), fontWeight: FontWeight.w600),
                              ),
                              Text(
                                c.tr('منصة آلين', ku: 'پلاتفۆرمی ئالین', en: 'Alin Platform'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: roomy ? 22 : 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.25),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _HeaderAction(
                        tooltip: c.tr('الإشعارات', ku: 'ئاگادارکردنەوەکان', en: 'Notifications'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                        ),
                        child: Badge(
                          isLabelVisible: unread > 0,
                          backgroundColor: AlinTheme.orange,
                          textColor: AlinTheme.onOrange,
                          label: Text(unread > 99 ? '99+' : '$unread', style: const TextStyle(fontWeight: FontWeight.w800)),
                          child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _HeaderAction(
                        tooltip: c.tr('راسل الدعم', ku: 'پەیوەندی بە پشتگیری', en: 'Contact support'),
                        onPressed: () => showSupportSheet(context),
                        child: SvgPicture.string(AlinIcons.support, width: 25, height: 25),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      body: Column(
        children: [
          header(),
          Expanded(child: IndexedStack(index: index, children: pages)),
        ],
      ),
      bottomNavigationBar: _AlinBottomBar(
        selectedPage: index,
        cartCount: c.cartCount,
        onHome: () => setState(() => index = 0),
        onCart: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
        onFavorites: () => setState(() => index = 1),
        onTracking: () => setState(() => index = 2),
        onAccount: () => setState(() => index = 3),
        homeLabel: c.tr('الرئيسية', ku: 'سەرەکی', en: 'Home'),
        cartLabel: c.tr('السلة', ku: 'سەبەتە', en: 'Cart'),
        favoritesLabel: c.tr('المفضلة', ku: 'دڵخوازەکان', en: 'Favorites'),
        trackingLabel: c.tr('التتبع', ku: 'بەدواداچوون', en: 'Tracking'),
        accountLabel: c.tr('حسابي', ku: 'هەژمارەکەم', en: 'Account'),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  const _HeaderAction({required this.tooltip, required this.onPressed, required this.child});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }
}

/// Bottom bar from the approved design: four drawn icons and a raised orange
/// cart button in the middle.
class _AlinBottomBar extends StatelessWidget {
  final int selectedPage;
  final int cartCount;
  final VoidCallback onHome;
  final VoidCallback onCart;
  final VoidCallback onFavorites;
  final VoidCallback onTracking;
  final VoidCallback onAccount;
  final String homeLabel;
  final String cartLabel;
  final String favoritesLabel;
  final String trackingLabel;
  final String accountLabel;

  const _AlinBottomBar({
    required this.selectedPage,
    required this.cartCount,
    required this.onHome,
    required this.onCart,
    required this.onFavorites,
    required this.onTracking,
    required this.onAccount,
    required this.homeLabel,
    required this.cartLabel,
    required this.favoritesLabel,
    required this.trackingLabel,
    required this.accountLabel,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final grey = dark ? '#8EA0BC' : '#8494AD';
    final page = Theme.of(context).scaffoldBackgroundColor;
    return Container(
      color: page,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: SizedBox(
            height: 74,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _BottomItem(label: homeLabel, svg: AlinIcons.home(selectedPage == 0, grey), selected: selectedPage == 0, onTap: onHome)),
                      Expanded(child: _BottomItem(label: favoritesLabel, svg: AlinIcons.favorite(selectedPage == 1, grey), selected: selectedPage == 1, onTap: onFavorites)),
                      const Expanded(child: SizedBox()),
                      Expanded(child: _BottomItem(label: trackingLabel, svg: AlinIcons.tracking(selectedPage == 2, grey), selected: selectedPage == 2, onTap: onTracking)),
                      Expanded(child: _BottomItem(label: accountLabel, svg: AlinIcons.account(selectedPage == 3, grey), selected: selectedPage == 3, onTap: onAccount)),
                    ],
                  ),
                ),
                Positioned(
                  top: -10,
                  child: GestureDetector(
                    onTap: onCart,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AlinTheme.orange,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: page, width: 5),
                          ),
                          child: Badge(
                            isLabelVisible: cartCount > 0,
                            alignment: AlignmentDirectional.topEnd,
                            backgroundColor: AlinTheme.blue,
                            label: Text(cartCount > 99 ? '99+' : '$cartCount', style: const TextStyle(fontWeight: FontWeight.w800)),
                            child: Center(child: AlinSvg(AlinIcons.bag('#3A2400'), size: 24)),
                          ),
                        ),
                        Text(cartLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: dark ? AlinTheme.orange : AlinTheme.onOrange)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  final String label;
  final String svg;
  final bool selected;
  final VoidCallback onTap;

  const _BottomItem({required this.label, required this.svg, required this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 46,
            height: 30,
            decoration: BoxDecoration(
              color: selected ? (dark ? const Color(0xFF1C3A6E) : AlinTheme.softBlue) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: AlinSvg(svg, size: 23)),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? primary : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
