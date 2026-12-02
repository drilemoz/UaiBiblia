# Uai Bíblia — continuidade

Base: `0.1.0-alpha.25+25`. Versão atual: `0.1.0-alpha.26+26` (CI usa o número da execução como build Android). Flutter/Dart, Android/Kotlin, ID `br.com.uai.uai_biblia`, SDK 36. Preservado o workflow único e os APKs universal, ARM 32/64 e x86_64.

## Alpha.26 — atlas bíblico
- `lib/study/atlas.dart`: 34 locais, 25 marcadores, seis viagens e 25 etapas; referências estáveis e vínculos aos catálogos existentes.
- `lib/study/atlas_ui.dart` e `atlas_land.dart`: abas, pesquisa, filtros, fichas, mapa offline com costa simplificada (Natural Earth, domínio público), zoom e lista acessível dos marcadores. Regiões extensas e locais incertos ficam sem ponto; não há rotas reconstruídas.
- `lib/main.dart`, `people_ui.dart`, `timeline_ui.dart`: atalho inicial, navegação bidirecional e propagação das solicitações de leitura e Gemini através das rotas de estudo.
- `test/atlas_test.dart`: cinco testes Flutter acrescentados. Verificação estática de IDs e 13 testes Python passaram; Flutter SDK indisponível, testes Flutter e APK aguardam CI. Coordenadas e descrições são aproximadas e não passaram por revisão histórico-arqueológica independente. Mantida a correção de insets da Alpha.25.

## Alpha.25 — cronologia e insets Android
- `lib/system_window.dart`: SafeArea acima do Navigator via MaterialApp.builder, consumindo as margens do sistema uma única vez e preservando viewInsets do teclado. Área externa usa fundo do tema e ícones de sistema com contraste.
- `lib/study/timeline.dart` e `timeline_ui.dart`: 36 acontecimentos em oito períodos, busca offline, filtros, detalhes, referências e navegação para personagens. Não atribui datas absolutas nem pretende resolver divergências cronológicas.
- `lib/main.dart`: atalho em Explore a Bíblia e tratamento compartilhado de solicitações de leitura/explicação dos módulos de estudo.
- Testes novos em `test/system_window_test.dart` e `test/timeline_test.dart`. SDK Flutter indisponível localmente; testes Flutter, compilação e teste visual no Android 16 pendentes. SDK 36, dependências, catálogo, ID e workflow preservados.

## Alpha.24 — correções da execução 22 do CI
- 79 testes Flutter aprovados, dois falharam na execução anterior. O APK não foi gerado.
- `lib/search_ui.dart`: Material com cor, contorno e recorte arredondado substitui Container decorado; preserva região de toque, foco, histórico e sugestões.
- `lib/study/people_ui.dart`: chave estável por ID nos resultados; `test/people_test.dart` usa a chave em vez de texto ambíguo. `test/search_test.dart` verifica ausência de exceções.
- Catálogo, SDK, dependências e workflow preservados. Testes Flutter e APK aguardam nova execução do CI.

## Alpha.23 — personagens e genealogias
- `lib/study/people.dart`: catálogo parcial, 104 personagens, 143 relações, oito grupos e busca normalizada. Identidades distintas para homônimos; referências independentes de tradução; paternidade familiar de José distinta de vínculos parentais.
- `lib/study/people_ui.dart`: telas próprias, visualizador de três níveis com outros pais dos filhos, zoom e pan, fichas e navegação por relações. Mateus 1 e Lucas 3 são lidos separadamente do texto instalado, sem harmonização. Não há datas, atlas ou cronologia nesta versão.
- `lib/main.dart`: atalho em Explore a Bíblia, resultado separado do catálogo na pesquisa lexical e integração com leitor e Gemini existente. O catálogo independe dos filtros de versículos; usa a tradução de leitura atual.
- `test/people_test.dart`: testes de integridade, busca, distinção de vínculos, navegação, árvore e relatos. Verificações Python locais executadas; Flutter/Dart SDK indisponíveis neste ambiente, análise, testes Flutter e APK pendentes no CI. Sem alteração de dependências, ID, SDK 36 ou workflow.

## Alpha.22 — refinamento visual da pesquisa
- `lib/search_ui.dart`: campo arredondado com histórico e sugestões integrados, exclusão individual, grade de seis assuntos (3 colunas em telas normais, 2 em telas estreitas ou fonte ampliada), catálogo de 18 termos, referências alinhadas e indicador offline discreto.
- `lib/main.dart`: controle de foco, painel limitado à altura disponível, fechamento ao confirmar ou sair, filtro ativo destacado e resultados preservados. Histórico mantém a mesma chave local e não aparece fora do campo.
- `lib/study_library.dart`: sugestões de referências válidas pelos livros instalados e vocabulário local do índice para completar a última palavra (normalizado sem acentos), sem consulta remota. A primeira indexação continua síncrona e tem custo adicional de memória; sem benchmark em aparelho. Catálogo inicia pesquisa lexical, não semântica.
- `test/search_test.dart`: atualização do teste da tela inicial e três cenários adicionais de referência, completamento e foco/histórico. Sem alteração de dependências, SDK 36 ou workflow. Flutter analyze/test e compilação ainda dependem do GitHub Actions; validar aparência em aparelho, com teclado, fontes ampliadas e tema escuro.

## Alpha.21
- `lib/study_library.dart`: índice local reutilizável de uma tradução, palavras inteiras, prefixos, frase sem pontuação, qualquer palavra, classificação por correspondências e referência com aliases e intervalos unidos. Mantidos contratos existentes de pastas, favoritos e resolução de IDs.
- `lib/search_ui.dart`: painel de filtros, sugestões, histórico, cartões de resultados com destaques e menu de ações. `lib/main.dart`: debounce, tradução independente, paginação, histórico local `search_history_v1` (até 12 termos, fora do backup), ações e abertura do capítulo na tradução correta.
- `test/search_test.dart`: sete cenários novos. `docs/SEARCH.md`: regras, privacidade e validação. SDK 36, dependências, integração nativa e workflow preservados. Primeira indexação síncrona; classificação lexical, sem IA. Sem confirmação de build da alpha.20. Flutter analyze/test e APK pendentes no CI.
- Próximas etapas: confirmar CI e testar busca em aparelho de baixo desempenho; considerar indexação em isolate se as medições justificarem.

## Alpha.20
- `lib/backup.dart`: contrato JSON v1, lista explícita de campos, validação de tipos/limites, prévia e gravação com diário local de recuperação de melhor esforço.
- `lib/backup_ui.dart`: painel exclusivo com exportação, importação, confirmação e informações de privacidade. `native/MainActivity.kt`: seletor Android Storage Access Framework, leitura/gravação em thread, limite 4 MiB, cancelamento sem modificar dados.
- `lib/main.dart`: acesso em Ajustes, recarga dos registros e preferências, bloqueio de avisos concorrentes e recuperação de importação interrompida ao iniciar.
- `test/backup_test.dart`: cinco cenários novos. SDK 36, workflow e dependências preservados. Testes Flutter/Android pendentes; não recebemos confirmação de build da alpha.19.
- Próximas etapas: validar CI e fluxo em aparelho, considerar mesclagem de backups, criptografia opcional e acessibilidade.

## Alpha.19
- `lib/study_library.dart`: organização adicional de favoritos em pastas, resolução de registros e mecanismo de pesquisa local com filtros e cache da última consulta.
- `lib/main.dart`: central Salvos com categorias, filtros de texto e cor, operações independentes, menu de pastas e editor de notas com confirmação de exclusão. Busca com debounce de 300 ms, referência/intervalo, frase/palavras, escopo e paginação de 200.
- Preservados os dados legados em `saved`, `marks` e `notes`; novo JSON `study_folders_v1` schema 1. Remover pasta ou vínculo não apaga registros. Registros de traduções ausentes continuam visíveis e editáveis quando aplicável. Sem sincronização ou dependências novas.
- `test/study_library_test.dart`: seis cenários preparados. Testes Python e verificações estáticas locais; Flutter analyze, Flutter test e geração de APK dependem de nova execução. Não recebemos confirmação do CI da alpha.18.
- Próximas melhorias sugeridas: exportação/importação local de dados de estudo, revisão de desempenho em aparelho e melhorias de acessibilidade.

## Alpha.18
- Release 17: SDK 36, assinatura, traduções e dependências aprovados. Análise Dart interrompida por três erros de sintaxe em `lib/main.dart:333`; testes Flutter e build não iniciados.
- Corrigido o parêntese excedente em `homeShortcut`, com reescrita multilinha equivalente. Nenhum recurso removido; não foram desativados testes ou verificações do CI.
- Notas atuais separadas do histórico; versão e build locais incrementados. Testes Python e verificações estáticas locais; análise Dart, testes Flutter e APK aguardam CI.
- Próxima etapa funcional, após validação: anotações, favoritos por pastas e pesquisa.

## Alpha.17
- `lib/reading_plan.dart`: planos por referências reais, progresso confirmado, meta diária, sequência e persistência JSON local versionada.
- `lib/reading_plan_ui.dart`: painel de seleção, progresso, meta, próximas leituras e lista completa com confirmação reversível.
- `lib/main.dart`: cartão de progresso no início, confirmação no fim do capítulo e devocional diário com perguntas fixas. Histórico de visitas preservado e separado da conclusão de leitura.
- Progresso compartilhado entre planos/traduções; meta contabiliza novos capítulos confirmados por data local. Sem sincronização remota, notificações ou nova dependência.
- `test/reading_plan_test.dart`: quatro testes novos preparados. Testes Python locais, verificação do ZIP e dos metadados; análise Dart, testes Flutter e APK pendentes no CI.

## Alpha.16
- `lib/home_content.dart`: seleção diária por data, referências independentes da tradução, sorteio offline, temas e atividade local.
- `lib/main.dart`: tela inicial sem atalhos redundantes, acesso aos testamentos, histórico (até 100 capítulos recentes), contadores reais de capítulos abertos/dias/favoritos, cartão diário com ações. Não contabiliza capítulos como lidos integralmente.
- `lib/al_core/ui.dart`: apoio compacto com ícones e Pix local confiável; ausência de QR não aparece na interface.
- `test/home_content_test.dart`: quatro cenários de lógica. Sem novas dependências. Planos, metas e devocionais pendentes. Testes Flutter e APK pendentes de CI.

## Alpha.15
- `reader_preferences.dart`: painel de aparência e comparação responsiva. `main.dart`: rotas separadas, persistência de alinhamento e comparação, inversão de traduções preservando o último versículo registrado quando correspondente.
- `release_notes.dart`: isolamento de notas atuais de releases legados. `al_core/ui.dart` e `update_center.dart`: formatação reutilizada, aviso compacto e histórico separado. `docs/release-history.md` preserva as notas anteriores e é incluído como asset.
- Novos testes de preferências, layout e notas; SDK 36, workflow e distribuição preservados. Validação Flutter/Android pendente por ausência do SDK local.

## Alpha.14
- `lib/reader_toolbar.dart`: barra de sete ações com rótulos sob os ícones, estados ativos e rolagem quando necessário. `lib/main.dart`: Explicar capítulo, seleção ou trecho narrado; proteção contra pop-ups duplicados e player mais compacto.
- `lib/explanation_format.dart`: parser local de títulos, parágrafos, negrito, itálico, listas, citações e divisores, sem HTML; texto limpo para copiar, compartilhar e ouvir. `lib/online.dart`: diálogo de largura adaptável, margens reduzidas, cabeçalho com referência e controles fixos. Narração interrompida antes da explicação para evitar conflitos de voz.
- `test/reader_presentation_test.dart`: 6 novos cenários (formatação, temas, barra responsiva e acionamento). Preservados testes e workflow anteriores. Versão e notas locais/remotas atualizadas; nenhuma nova dependência.
- Validação local: 13 testes Python, consistência de versão e ZIP, verificação estrutural. Flutter/SDK Android indisponíveis; testes Dart, build e visualização em aparelho ainda pendentes. A sincronização da narração continua aproximada.

## Alpha.13
- Release 12: SDK, assinatura, traduções, dependências e análise Flutter aprovados (8 infos não fatais); 32 testes Flutter passaram e 1 falhou na linha 66 de `test/al_core_test.dart`, ao procurar o nome do app na tela Sobre. O build APK não iniciou.
- O cabeçalho existe na UI; a provável causa é a reutilização de árvore/navegador e posição de rolagem entre temas. Separados os cenários claro/escuro em testes independentes, com verificação da luminosidade efetiva, versão, mural vazio, navegação de retorno e rolagem explícita até o cabeçalho.
- Mantidos os demais testes e todas as verificações de qualidade. Nenhuma alteração funcional da UI, dependência ou workflow; somente testes, versão e documentação.
- 13 testes Python e verificações estáticas locais; os 34 testes Flutter esperados e o build da alpha.13 dependem de nova execução no GitHub Actions. A hipótese da rolagem ainda não foi reproduzida localmente (Flutter/SDK ausentes).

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
