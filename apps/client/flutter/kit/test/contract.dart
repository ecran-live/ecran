// Where the contract's files are, for the tests that hold the kit to
// them: `packages/contract` of this repository, the same files the
// server's tests and the Swift kit's read. The tests run in the kit's own
// folder.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

final Directory contract = Directory('../../../../packages/contract');

/// One of the pairing's vector files.
Map<String, dynamic> vectors(String name) =>
    jsonDecode(File('${contract.path}/vectors/$name').readAsStringSync()) as Map<String, dynamic>;

/// Every example of a kind, good or bad, by its file's name.
Map<String, String> examples(String kind, String side) {
  final folder = Directory('${contract.path}/examples/$kind/$side');
  return {
    for (final file in folder.listSync().whereType<File>().where((f) => f.path.endsWith('.json')))
      file.uri.pathSegments.last.replaceAll('.json', ''): file.readAsStringSync(),
  };
}

Uint8List unhex(String s) =>
    Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
