// The pairing's arithmetic, held to the two files every side of a pairing
// is held to: `packages/contract/vectors`.

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecran_kit/pairing/curve.dart';
import 'package:ecran_kit/pairing/pairing.dart';
import 'package:ecran_kit/pairing/seal.dart' as sealing;
import 'package:ecran_kit/pairing/strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract.dart';

typedef Json = Map<String, dynamic>;

Json part(Json of, String name) => of[name] as Json;
List<Json> list(Json of, String name) => (of[name] as List<dynamic>).cast<Json>();
String text(Json of, String name) => of[name] as String;
Uint8List bytes(Json of, String name) => unhex(text(of, name));

void main() {
  final draft = vectors('cpace-x25519-sha512.json');
  final whole = vectors('pairing.json');

  test("the draft's strings", () {
    final strings = part(draft, 'strings');
    for (final v in list(strings, 'prepend_len')) {
      expect(hex(prependLen(bytes(v, 'data'))), v['out']);
    }
    for (final v in list(strings, 'lv_cat')) {
      expect(hex(lvCat([for (final p in (v['parts'] as List<dynamic>).cast<String>()) unhex(p)])), v['out']);
    }
    for (final v in list(strings, 'transcript')) {
      expect(hex(transcript(bytes(v, 'ya'), bytes(v, 'ada'), bytes(v, 'yb'), bytes(v, 'adb'))), v['out']);
    }
  });

  test("the draft's generator", () {
    final g = part(draft, 'generator');
    expect(hex(generatorString(dsi, bytes(g, 'prs'), bytes(g, 'ci'), bytes(g, 'sid'), 128)), g['string']);
    expect(hex(generator(bytes(g, 'prs'), bytes(g, 'ci'), bytes(g, 'sid'))), g['point']);
  });

  test("the draft's exchange", () {
    final g = part(draft, 'generator'), e = part(draft, 'exchange');
    final point = generator(bytes(g, 'prs'), bytes(g, 'ci'), bytes(g, 'sid'));
    expect(hex(x25519(bytes(e, 'ya'), point)!), e['Ya']);
    expect(hex(x25519(bytes(e, 'yb'), point)!), e['Yb']);
    final k = x25519(bytes(e, 'ya'), bytes(e, 'Yb'))!;
    expect(hex(k), e['K']);
    expect(hex(x25519(bytes(e, 'yb'), bytes(e, 'Ya'))!), e['K']);
    expect(
      hex(intermediateKey(bytes(g, 'sid'), k, bytes(e, 'Ya'), bytes(e, 'ada'), bytes(e, 'Yb'), bytes(e, 'adb'))),
      e['ISK'],
    );
  });

  test('the points that must be refused', () {
    final low = part(draft, 'low_order');
    for (final v in list(low, 'points')) {
      final out = x25519(bytes(low, 'scalar'), bytes(v, 'u'));
      expect(out == null ? null : hex(out), v['out'], reason: text(v, 'u'));
    }
  });

  PairingAsk asked(String code) =>
      PairingAsk(code, session: bytes(whole, 'session'), scalar: bytes(part(whole, 'device'), 'scalar'));

  test("one whole pairing of Ecran's", () {
    final ask = asked(text(whole, 'code'));
    expect(hex(channel), whole['channel']);
    expect(hex(ask.message), part(whole, 'device')['message']);

    final proofs = part(whole, 'proofs');
    final session = ask.hear(bytes(part(whole, 'server'), 'message'), bytes(proofs, 'server'));
    expect(hex(session.key), whole['key']);
    expect(hex(session.deviceProof), proofs['device']);

    final mine = part(part(whole, 'sealed'), 'by_the_device'), theirs = part(part(whole, 'sealed'), 'by_the_server');
    expect(hex(session.sealingKey(text(mine, 'label'))), mine['key']);
    expect(hex(session.seal(utf8.encode(text(mine, 'plain')))), mine['sealed']);
    expect(hex(session.sealingKey(text(theirs, 'label'))), theirs['key']);
    expect(utf8.decode(session.open(bytes(theirs, 'sealed'))), theirs['plain']);
  });

  test('a proof that is not the one due gives no session', () {
    expect(
      () => asked('11112222').hear(bytes(part(whole, 'server'), 'message'), bytes(part(whole, 'proofs'), 'server')),
      throwsA(PairingFault.notTheProofDue),
    );
  });

  test('a message that is none gives no session', () {
    final proof = bytes(part(whole, 'proofs'), 'server');
    final ask = asked(text(whole, 'code'));
    expect(() => ask.hear(Uint8List(32), proof), throwsA(PairingFault.notAMessage));
    expect(() => ask.hear(Uint8List(31)..[0] = 9, proof), throwsA(PairingFault.notAMessage));
  });

  test('what was changed on the way does not open', () {
    final theirs = part(part(whole, 'sealed'), 'by_the_server');
    final sealed = bytes(theirs, 'sealed');
    sealed[3] ^= 1;
    expect(sealing.open(bytes(theirs, 'key'), sealed), isNull);
    expect(sealing.open(bytes(theirs, 'key'), Uint8List(15)), isNull);
  });
}
