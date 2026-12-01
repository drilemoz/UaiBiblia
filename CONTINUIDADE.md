# Uai Bíblia — continuidade

Base: `0.1.0-alpha.9+9`. Versão atual: `0.1.0-alpha.10+10` (CI usa o número da execução como build Android). Flutter/Dart, Android/Kotlin, ID `br.com.uai.uai_biblia`, SDK 36. Preservado o workflow único e os APKs universal, ARM 32/64 e x86_64.

## Entregue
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
