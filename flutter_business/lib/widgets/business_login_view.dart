import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'business_app_mark.dart';
import 'business_brand.dart';

/// Sign-in page for every business account: admin, teacher, library,
/// printer and courier. Holds no data logic; the caller signs in.
class BusinessLoginView extends StatefulWidget {
  final TextEditingController username;
  final TextEditingController password;
  final bool busy;
  final bool loadingRecall;
  final bool remember;
  final String? error;
  final bool savesPassword;
  final ValueChanged<bool> onRememberChanged;
  final VoidCallback onSubmit;

  const BusinessLoginView({
    super.key,
    required this.username,
    required this.password,
    required this.busy,
    required this.loadingRecall,
    required this.remember,
    required this.error,
    required this.savesPassword,
    required this.onRememberChanged,
    required this.onSubmit,
  });

  static const roles = [
    (Icons.admin_panel_settings_outlined, 'الإدارة'),
    (Icons.school_outlined, 'المدرس'),
    (Icons.storefront_outlined, 'المكتبة'),
    (Icons.print_outlined, 'المطبعة'),
    (Icons.delivery_dining_outlined, 'المندوب'),
  ];

  @override
  State<BusinessLoginView> createState() => _BusinessLoginViewState();
}

class _BusinessLoginViewState extends State<BusinessLoginView> {
  final passwordFocus = FocusNode();
  bool obscure = true;
  bool capsLock = false;

  static const _ink = BusinessBrand.ink;
  static const _muted = BusinessBrand.muted;
  static const _gradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF102B4E), Color(0xFF174F78), Color(0xFF0F777B)],
  );

  bool get locked => widget.busy || widget.loadingRecall;

  @override
  void dispose() {
    passwordFocus.dispose();
    super.dispose();
  }

  void _checkCaps() {
    final on = HardwareKeyboard.instance.lockModesEnabled.contains(
      KeyboardLockMode.capsLock,
    );
    if (on != capsLock) setState(() => capsLock = on);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BusinessBrand.runtimeBackground,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return wide ? _wide() : _narrow(constraints.maxWidth);
      },
    ),
  );

  Widget _narrow(double width) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: Column(
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: _gradient),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 64),
              child: Column(
                children: [
                  _logo(68),
                  const SizedBox(height: 14),
                  const Text(
                    'منصة الين للأعمال',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'الطلبات والملازم والفلوس بمكان واحد',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFD7E7F2), fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -40),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: width >= 520 ? 40 : 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _card(compact: true),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _wide() => Row(
    children: [
      Expanded(
        flex: 5,
        child: Container(
          decoration: const BoxDecoration(gradient: _gradient),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(56),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _logo(88),
                      const SizedBox(height: 28),
                      const Text(
                        'منصة الين للأعمال',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'كل حساب يشوف شغله: الإدارة تتابع الطلبات والفلوس، والمدرس ملازمه وأرباحه، والمكتبة والمطبعة طلبات التجهيز، والمندوب توصيلاته.',
                        style: TextStyle(
                          color: Color(0xFFD7E7F2),
                          fontSize: 17,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 32),
                      _feature(
                        Icons.inventory_2_outlined,
                        'الطلبات خطوة بخطوة',
                        'من الطلب لحد ما يتسلّم للطالب',
                      ),
                      _feature(
                        Icons.account_balance_wallet_outlined,
                        'حسابات واضحة',
                        'إلك وعليك، وسندات لكل مبلغ',
                      ),
                      _feature(
                        Icons.insights_outlined,
                        'تقارير',
                        'المبيعات والأرباح والأكثر طلباً',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Expanded(
        flex: 4,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _card(compact: false),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _logo(double size) => Container(
    padding: EdgeInsets.all(size * .14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(size * .3),
      border: Border.all(color: Colors.white.withValues(alpha: .2)),
    ),
    child: BusinessAppMark(size: size),
  );

  Widget _feature(IconData icon, String title, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                text,
                style: const TextStyle(color: Color(0xFFD7E7F2), fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _card({required bool compact}) => Material(
    color: Colors.white,
    elevation: compact ? 6 : 0,
    shadowColor: const Color(0x22102B4E),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: BusinessBrand.border),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, compact ? 22 : 30, 20, 20),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تسجيل الدخول',
              style: TextStyle(
                fontSize: compact ? 22 : 26,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'اكتب اسم المستخدم وكلمة المرور اللي انطتك ياها الإدارة',
              style: TextStyle(color: _muted, height: 1.5),
            ),
            const SizedBox(height: 22),
            _label('اسم المستخدم'),
            TextField(
              controller: widget.username,
              enabled: !locked,
              autofillHints: const [AutofillHints.username],
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => passwordFocus.requestFocus(),
              decoration: const InputDecoration(
                hintText: 'مثلاً: ali',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 14),
            _label('كلمة المرور'),
            Focus(
              // Only listens for keys to spot Caps Lock; never takes focus,
              // so Tab goes straight from the user name to the password.
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, _) {
                _checkCaps();
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: widget.password,
                focusNode: passwordFocus,
                enabled: !locked,
                autofillHints: const [AutofillHints.password],
                obscureText: obscure,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => widget.onSubmit(),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
            ),
            if (capsLock)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(Icons.keyboard_capslock_rounded,
                        size: 16, color: BusinessBrand.warning),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'الأحرف الكبيرة شغالة (Caps Lock)',
                        style: TextStyle(
                          fontSize: 13,
                          color: BusinessBrand.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: locked ? null : () => widget.onRememberChanged(!widget.remember),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'تذكّرني على هذا الجهاز',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          Text(
                            widget.savesPassword
                                ? 'تنحفظ بيانات الدخول بأمان على هذا الجهاز بس'
                                : 'ينحفظ اسم المستخدم، وكلمة المرور يحفظها المتصفح إذا تريد',
                            style: const TextStyle(fontSize: 12.5, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: widget.remember,
                      onChanged: locked ? null : widget.onRememberChanged,
                    ),
                  ],
                ),
              ),
            ),
            if (widget.error != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF5C2C2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Color(0xFFB42318), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.error!,
                        style: const TextStyle(
                          color: Color(0xFFB42318),
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: locked ? null : widget.onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: locked
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.busy ? 'دا نسجّل دخولك…' : 'دا نجهّز…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )
                  : const Text('دخول'),
            ),
            const SizedBox(height: 14),
            const Text(
              'نسيت كلمة المرور؟ اطلب من إدارة المنصة تعيّنلك وحدة جديدة',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _muted, height: 1.5),
            ),
            const Divider(height: 28),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final role in BusinessLoginView.roles)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: BusinessBrand.runtimeBackground,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(role.$1, size: 15, color: _muted),
                        const SizedBox(width: 4),
                        Text(
                          role.$2,
                          style: const TextStyle(fontSize: 12.5, color: _muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
    ),
  );
}
