import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';

void main() {
  test('public label stays separate from identity, contacts and IDs', () {
    final data = <String, dynamic>{
      'id': 'private',
      'accountType': 'parent',
      'email': 'private@example.invalid',
      'login': 'private',
    };
    expect(AuthUser.fromJson(data).displayName, '—');
    data.addAll({
      'firstName': 'Алия',
      'lastName': 'Саид',
      'patronymic': 'Алиевна',
    });
    expect(AuthUser.fromJson(data).displayName, 'Алия Саид');
    data['displayName'] = ' علياء ';
    final user = AuthUser.fromJson(data);
    expect(user.displayName, 'علياء');
    expect(user.fullName, 'Саид Алия Алиевна');
    data['displayName'] = '';
    data['lastName'] = null;
    expect(AuthUser.fromJson(data).displayName, 'Алия');
  });
}
