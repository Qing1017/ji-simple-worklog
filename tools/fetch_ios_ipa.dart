import 'dart:convert';
import 'dart:io';

const String repo = 'Qing1017/ji-simple-worklog';
const String workflowFile = 'ios-unsigned.yml';

final HttpClient _client = HttpClient()
  ..connectionTimeout = const Duration(seconds: 25);

Future<Map<String, dynamic>> _api(
  String path, {
  String method = 'GET',
  String token = '',
  Object? body,
}) async {
  final Uri uri = Uri.parse('https://api.github.com$path');
  final HttpClientRequest req = await _client.openUrl(method, uri);
  req.headers.set('Accept', 'application/vnd.github+json');
  req.headers.set('X-GitHub-Api-Version', '2022-11-28');
  if (token.isNotEmpty) req.headers.set('Authorization', 'Bearer $token');
  if (body != null) {
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(body));
  }
  final HttpClientResponse res = await req.close();
  final String text = await res.transform(utf8.decoder).join();
  if (res.statusCode >= 400) {
    throw Exception('HTTP ${res.statusCode}: $text');
  }
  if (text.isEmpty) return <String, dynamic>{};
  return jsonDecode(text) as Map<String, dynamic>;
}

Future<void> main() async {
  final String token = Platform.environment['GHP_TOKEN'] ?? '';
  if (token.isEmpty) {
    stderr.writeln('missing GHP_TOKEN');
    exit(2);
  }

  stdout.writeln('waiting for a run of $workflowFile ...');
  int? runId;
  for (int i = 0; i < 30; i++) {
    await Future<void>.delayed(const Duration(seconds: 5));
    final Map<String, dynamic> runs =
        await _api('/repos/$repo/actions/workflows/$workflowFile/runs?per_page=1', token: token);
    final List<dynamic> list = (runs['workflow_runs'] as List<dynamic>?) ?? <dynamic>[];
    if (list.isEmpty) continue;
    final Map<String, dynamic> run = list.first as Map<String, dynamic>;
    runId = run['id'] as int?;
    stdout.writeln('run $runId status=${run['status']}');
    break;
  }
  if (runId == null) {
    stderr.writeln('no run started');
    exit(3);
  }

  for (int i = 0; i < 90; i++) {
    final Map<String, dynamic> run = await _api('/repos/$repo/actions/runs/$runId', token: token);
    final String status = run['status'] as String? ?? '';
    stdout.writeln('[${DateTime.now().toIso8601String().substring(11, 19)}] status=$status conclusion=${run['conclusion']}');
    if (status == 'completed') {
      if (run['conclusion'] != 'success') {
        stderr.writeln('BUILD FAILED: ${run['html_url']}');
        exit(4);
      }
      break;
    }
    await Future<void>.delayed(const Duration(seconds: 20));
  }

  final Map<String, dynamic> arts = await _api('/repos/$repo/actions/runs/$runId/artifacts', token: token);
  final List<dynamic> items = (arts['artifacts'] as List<dynamic>?) ?? <dynamic>[];
  if (items.isEmpty) {
    stderr.writeln('no artifact');
    exit(5);
  }
  final Map<String, dynamic> art = items.first as Map<String, dynamic>;
  final String name = art['name'] as String;
  final String zipUrl = art['archive_download_url'] as String;
  stdout.writeln('downloading artifact $name');

  final HttpClientRequest req = await _client.getUrl(Uri.parse(zipUrl));
  req.headers.set('Authorization', 'Bearer $token');
  req.headers.set('Accept', 'application/vnd.github+json');
  final HttpClientResponse res = await req.close();
  if (res.statusCode != 200) {
    stderr.writeln('artifact download failed HTTP ${res.statusCode}');
    exit(6);
  }
  final Directory out = Directory(
    '${Platform.environment['USERPROFILE'] ?? '.'}\\Documents\\deepseek-harness\\default-workspace',
  );
  final Directory tmp = Directory('${out.path}\\.ios_artifact');
  if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  tmp.createSync(recursive: true);
  final File zipFile = File('${tmp.path}\\$name.zip');
  final IOSink sink = zipFile.openWrite();
  await res.pipe(sink);
  stdout.writeln('saved ${zipFile.path} (${zipFile.lengthSync()} bytes)');

  final ProcessResult unzip = Process.runSync(
    'C:/Windows/system32/tar.exe',
    <String>['-xf', zipFile.path, '-C', tmp.path],
  );
  if (unzip.exitCode != 0) {
    stderr.writeln('unzip failed: ${unzip.stderr}');
    exit(7);
  }
  final List<FileSystemEntity> found = tmp.listSync(recursive: true);
  final List<FileSystemEntity> ipas = found
      .whereType<File>()
      .where((File f) => f.path.toLowerCase().endsWith('.ipa'))
      .toList();
  if (ipas.isEmpty) {
    stderr.writeln('ipa not found in artifact');
    exit(8);
  }
  final String target = '${out.path}\\极简记工时-unsigned.ipa';
  File(ipas.first.path).copySync(target);
  stdout.writeln('IPA_READY $target ${File(target).lengthSync()}');
}