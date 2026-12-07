import 'package:flutter_test/flutter_test.dart';
import 'package:laguan/sources/subsonic_client.dart';

void main() {
  test('stream URL carries auth, client and song id', () {
    final client = SubsonicClient(
      baseUrl: 'http://example.test:4533/',
      username: 'user',
      password: 'secret',
    );

    final uri = client.streamUrl('abc123');

    expect(
      uri.toString(),
      startsWith('http://example.test:4533/rest/stream.view?'),
    );
    expect(uri.queryParameters['id'], 'abc123');
    expect(uri.queryParameters['u'], 'user');
    expect(uri.queryParameters['f'], 'json');
  });

  test('trailing slashes are stripped from the base URL', () {
    final client = SubsonicClient(
      baseUrl: 'http://example.test:4533///',
      username: 'user',
      password: 'secret',
    );

    expect(client.baseUrl, 'http://example.test:4533');
    expect(client.endpoint('ping').path, '/rest/ping.view');
  });
}
