import 'package:alin_business/core/account_roles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('editing an admin keeps the admin type', () {
    final role = AccountRoles.initial({'role': 'admin'});
    expect(role, 'admin');
    expect(AccountRoles.choices(role)['admin'], 'مدير');
  });

  test('a new account starts as a teacher and cannot be made admin', () {
    final role = AccountRoles.initial(null);
    expect(role, 'teacher');
    expect(AccountRoles.choices(role).containsKey('admin'), isFalse);
  });

  test('every type is offered as itself', () {
    for (final role in ['teacher', 'library', 'courier', 'printer', 'supplier', 'accountant', 'later']) {
      expect(AccountRoles.initial({'role': role}), role);
      expect(AccountRoles.choices(role).containsKey(role), isTrue);
    }
  });
}
