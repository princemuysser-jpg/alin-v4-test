Future<bool> enableWebPush(String jwt,String key,String baseUrl) async => false;
Future<bool> syncWebPush(String jwt,String key,String baseUrl) async => false;
Future<bool> disableWebPush(String jwt,String key,String baseUrl) async => false;

String webPushPermissionStatus() => 'native';

void playOrderChime() {}
