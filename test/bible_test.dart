import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
void main(){test('busca ignora acentos',(){expect(normalize('GÊNESIS João'), 'genesis joao');});test('rejeita versão incorreta',(){expect(()=>Bible.parse('{"id":"x"}',expectedId:'bl'),throwsFormatException);});test('rejeita conteúdo incompleto',(){expect(()=>Bible.parse('{"id":"bl","books":[]}',expectedId:'bl'),throwsFormatException);});}
