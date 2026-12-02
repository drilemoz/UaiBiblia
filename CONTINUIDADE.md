# Uai Bíblia — continuidade

Base: `0.1.0-alpha.11+11`. Versão atual: `0.1.0-alpha.12+12` (CI usa o número da execução como build Android). Flutter/Dart, Android/Kotlin, ID `br.com.uai.uai_biblia`, SDK 36. Preservado o workflow único e os APKs universal, ARM 32/64 e x86_64.

## Alpha.12
- Release 11 interrompido pelo warning `unused_import` de `test/gemini_reader_test.dart` (8 infos de depreciação não fatais). SDK, assinatura, traduções e dependências passaram; Flutter test e APK não executaram.
- Removida a importação; mantido `flutter analyze --no-fatal-infos` e o workflow original. Testes do Core usam versões fixas para cenários históricos e `sourceBuild` para o build padrão.
- Portal institucional: https://alsistemas.iguatama.online. Atualizados versão e notas locais, exemplo JSON e documentação.
- 13 testes Python, JSON/YAML, sintaxe Bash e consistência de versão verificados localmente. Nova análise Flutter, testes Dart e APK pendentes no CI.

## Alpha.11 (preservado)
- `lib/gemini_reader.dart`: controle de reprodução, timeline estimada, segmentação e proteção contra resultados obsoletos.
- `lib/main.dart`: player Gemini na leitura, destaque/rolagem e ações dos versículos.
- `lib/online.dart`: cache WAV por SHA-256, histórico de diagnóstico e diálogo de explicações.
- `native/MainActivity.kt`: estado, duração, posição, pausa, retomada e seek do MediaPlayer; SHA-256 para cache.
- 13 testes Python aprovados; novos testes Dart preparados (timeline, segmentação, cancelamento, métricas e histórico). Verificações estruturais de Dart/Kotlin, YAML, Bash e JSON realizadas.
- Validação real do Gemini, sincronização, reprodução, temas e compilação Android pendentes no dispositivo/CI. Cancelamento local não interrompe a requisição HTTP já enviada; a sincronização é estimada, não palavra por palavra.

## Entregue na alpha.10 (preservado)
- `lib/al_core/`: contrato local/remoto, persistência, avisos, Sobre e apoio.
- `lib/main.dart`: integração com ciclo de vida, navegação inicial, Ajustes e versão instalada.
- `lib/update_center.dart`: persistência de notas de release.
- `native/MainActivity.kt`: abertura de HTTPS/mailto, compartilhamento textual, detecção de atualização.
- `docs/AL_CORE.md`, `docs/al-core.example.json`, `docs/release-notes.md`: contrato, exemplo e changelog de publicação.

## Próximos passos
1. Executar GitHub Actions e validar APK instalado/atualizado em Android. Testar Flutter analyzer e todos os widgets/testes no CI.
2. Validar abertura de contatos, compartilhamento, modo escuro, primeira abertura e migração a partir de alpha.9.
3. Implementar endpoint oficial do portal conforme contrato e configurar `AL_CORE_ENDPOINT` no repositório. Integrar autenticação criptográfica antes de aceitar pagamentos remotos.
4. Fornecer política de privacidade oficial e payload Pix legítimo, caso desejado. Não simular apoiadores ou pagamentos.

O ZIP contém fontes, não APK. A Bíblia Livre é preparada pelo workflow como nas versões anteriores; não remover esse passo. Não modificar assinatura existente. Veja README para histórico das versões anteriores.
