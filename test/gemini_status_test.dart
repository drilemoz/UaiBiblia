import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/online.dart';

void main() {
  test('quota and billing errors are distinct', () {
    expect(const ApiFailure(429).quota, isTrue);
    expect(const ApiFailure(402).quota, isTrue);
    expect(const ApiFailure(403).quota, isFalse);
    expect(const ApiFailure(402).message, contains('Créditos'));
    expect(const ApiFailure(429).message, contains('429'));
  });
  test('retry delay from header and Google RetryInfo', () {
    final failure=ApiFailure.fromResponse(429,'5',{'error':{'details':[{'retryDelay':'12.3s'}]}});
    expect(failure.retrySeconds,13);
    expect(ApiFailure.fromResponse(429,null,{}).retrySeconds,isNull);
    expect(ApiFailure.fromResponse(503,'-1',{}).retrySeconds,isNull);
  });
  test('WAV duration calculated from RIFF chunks', () async {
    final dir=await Directory.systemTemp.createTemp('uai-wav-');
    try {
      final bytes=Uint8List(44+48000);final data=ByteData.sublistView(bytes);
      bytes.setRange(0,4,'RIFF'.codeUnits);data.setUint32(4,bytes.length-8,Endian.little);
      bytes.setRange(8,12,'WAVE'.codeUnits);bytes.setRange(12,16,'fmt '.codeUnits);
      data.setUint32(16,16,Endian.little);data.setUint16(20,1,Endian.little);data.setUint16(22,1,Endian.little);
      data.setUint32(24,24000,Endian.little);data.setUint32(28,48000,Endian.little);data.setUint16(32,2,Endian.little);data.setUint16(34,16,Endian.little);
      bytes.setRange(36,40,'data'.codeUnits);data.setUint32(40,48000,Endian.little);
      final file=await File('${dir.path}/test.wav').writeAsBytes(bytes);
      expect(await wavDuration(file),1000);
    } finally {await dir.delete(recursive:true);}
  });
}
