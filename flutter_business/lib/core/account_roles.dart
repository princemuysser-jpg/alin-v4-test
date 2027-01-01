/// Account types offered by the account editor.
class AccountRoles {
  const AccountRoles._();

  static const admin = 'admin';

  static const _labels = {
    'teacher': 'مدرس',
    'library': 'مكتبة',
    'courier': 'مندوب',
    'printer': 'مطبعة',
    'supplier': 'مورّد قرطاسية',
    'accountant': 'حسابات',
  };

  /// The type an account already has is never swapped for a default.
  static String initial(Map<String, dynamic>? existing) {
    final role = '${existing?['role'] ?? ''}'.trim();
    return role.isEmpty ? 'teacher' : role;
  }

  /// "Admin" is listed only while editing an admin; a type this version does
  /// not know is listed under its own name so saving keeps it.
  static Map<String, String> choices(String current) => {
        if (current == admin) admin: 'مدير',
        ..._labels,
        if (current != admin && !_labels.containsKey(current)) current: current,
      };
}
