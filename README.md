# Uai Bíblia — 0.1.0-alpha.26

Leitor bíblico Android em Flutter. App ID: `br.com.uai.uai_biblia`. Android compile/target 36, min 24. Flutter 3.50.0, Java 17.

## Alpha.26 — Atlas bíblico
Em Início > Explore a Bíblia, abra Atlas bíblico. São 34 locais com fichas, 25 marcadores aproximados e seis viagens selecionadas. O mapa offline usa contornos Natural Earth simplificados e não apresenta fronteiras ou rotas históricas. Fichas de locais, personagens e acontecimentos se interligam. Consulte [documentação](docs/ATLAS.md). Os testes Flutter e o APK ainda precisam ser validados no CI.

## Alpha.25 — Cronologia e áreas de sistema
Em Início > Explore a Bíblia, abra Cronologia bíblica: 36 acontecimentos organizados em oito períodos, busca, filtros, referências e personagens relacionados. A ordem é narrativa e aproximada, não uma datação histórica. A raiz do Navigator agora respeita as áreas do sistema Android, inclusive em rotas e modais. Testes Flutter e validação visual em dispositivo permanecem pendentes. Veja [documentação](docs/TIMELINE.md).

## Alpha.24 — Correções do CI
Corrige a superfície Material do campo de pesquisa e identifica os resultados de personagens por ID estável nos testes. Mantém integralmente o catálogo da Alpha.23. A execução 22 do CI registrou 79 testes aprovados e 2 falhas; a nova execução ainda precisa confirmar as correções.

## Alpha.23 — Personagens e genealogias
Em Início > Explore a Bíblia, abra Personagens e genealogias. O catálogo inicial inclui 104 fichas, oito famílias/grupos e 143 relações com referências. Pesquise por nome ou grafia alternativa, abra uma ficha, consulte a árvore interativa ou toque na referência para ler a Bíblia. Os dois relatos genealógicos de Jesus são independentes. O módulo funciona offline; Gemini é opcional, mediante ação explícita. Veja [documentação do módulo](docs/PEOPLE.md).

## Publicar no GitHub
1. Crie um repositório **público** (para download anônimo da tradução), extraia este ZIP na raiz e preserve a pasta `.github`.
2. Antes de enviar ao GitHub, configure os quatro secrets em Settings > Secrets and variables > Actions > New repository secret, usando o arquivo privado de assinatura entregue separadamente. Não envie o arquivo de assinatura ao repositório.
3. Envie para `main` ou abra Actions > Uai Bíblia — Android APK Release > Run workflow. O único workflow prepara o Android, baixa e valida as traduções, executa análise e testes, assina e publica quatro APKs diretamente em Releases (pré-release), junto do checksum e do arquivo opcional `bpm.json`, quando disponível e validado.
4. Não precisa de PAT: utiliza `github.token` com `contents: write`. Se as políticas da organização bloquearem publicação, ajuste a permissão do Actions. Preserve a mesma chave para atualizações Android.

## Executar localmente
Com Flutter 3.50.0, JDK 17 e SDK 36 instalados:
```
flutter create --platforms=android --org br.com.uai --project-name uai_biblia --no-pub /tmp/uai-biblia-native
cp -r /tmp/uai-biblia-native/android ./android
python tools/prepare_android.py
python tools/bibles.py
flutter pub get
flutter run
```
No APK local, o download de BPM só é habilitado se `BIBLE_DOWNLOAD_URL` for configurada via `--dart-define` com URL de um arquivo `bpm.json` criado pelo conversor. A compilação release exige os secrets de assinatura e `ANDROID_KEYSTORE_PATH`. Não é necessário servidor próprio.

## Conteúdo e licenças
- Bíblia Livre: © 2018 Diego Santos, Mario Sérgio e Marco Teles. [CC BY 3.0 Brasil](https://creativecommons.org/licenses/by/3.0/br/). [Fonte oficial da distribuição](https://ebible.org/find/details.php?id=porbr2018). Integrada no APK após o workflow.
- Bíblia Portuguesa Mundial: domínio público, rascunho ainda em revisão. [Fonte](https://ebible.org/bible/details.php?id=porbrbsl). Download pelo release correspondente ao APK, com cache privado no aparelho.
- O conversor reorganiza os arquivos VPL em JSON, sem modernizar o texto; registra URL e SHA-256 da origem. Apenas os 66 livros do cânone protestante são incluídos nesta versão. Outras versões só serão adicionadas com autorização adequada. A fonte é mutável; para builds reprodutíveis, deve-se fixar um snapshot auditado futuramente.

## Estado da versão
Implementação inicial: leitura, navegação por livros e capítulos, busca por texto/referências (até 200 resultados), seleção múltipla, cópia, destaques, favoritos, notas, comparação por referência exata, personalização e narração via TTS. A última referência tocada é salva. Armazenamento local: JSON e SharedPreferences, sem SQLite nesta versão. A tela inicial mostra passagem fixa para meditação, não uma seleção diária automática.

Pendências: validação real no Android, compartilhamento nativo, planos de leitura, IA, referências cruzadas, versículo diário dinâmico, rolagem automática, atualização automática pelo GitHub e cânones adicionais. A narração requer uma voz em português instalada; a disponibilidade offline depende do mecanismo do aparelho.

Testes locais executados: 3 testes Python de conversão (dados sintéticos); verificação de YAML e delimitadores Dart. Sem Flutter/Android SDK ou rede externa neste ambiente; não foi possível executar build, análise Dart, testes Flutter ou baixar e inspecionar os arquivos bíblicos completos. O primeiro workflow é a validação de integração real, não uma compilação já confirmada.

## Correção alpha.2
- Log do release 1: `sdkmanager: command not found`, código 127.
- O workflow instala explicitamente as ferramentas Android com `android-actions/setup-android@v3`, aceita licenças e instala plataforma 36 e build-tools 36.0.0.
- A etapa seguinte verifica os executáveis e a plataforma, normaliza as variáveis SDK e configura o Flutter.
- Mantidos o ID do aplicativo, o único workflow e os quatro secrets anteriores. Não é necessário gerar nova chave.
- Validação local: testes Python do conversor, estrutura YAML e sintaxe Bash das etapas. A execução no runner e o APK continuam pendentes.

## Correção alpha.3
- Release 2: SDK 36 e validação inicial da assinatura aprovados; download eBible falhou com HTTP 403.
- A Bíblia Livre usa como primeira opção o release oficial 2018.2.0 Textus Receptus do projeto blivre. Os arquivos VPL oficiais eBible são alternativas; o corpus BibleNLP/eBible é a última opção, com numeração alinhada e indicação nos créditos. O corpus não inclui notas; referências podem diferir da edição original.
- Downloads com timeout, limite de tamanho, tentativas para falhas transitórias e validação antes de gravar. A Bíblia Livre continua obrigatória: não é publicado APK sem texto validado.
- BPM é opcional: se todas as fontes falharem, não bloqueia o APK e a biblioteca informa indisponibilidade. O workflow publica BPM somente quando o arquivo existe e foi validado.
- Mantidos ID do app, SDK 36, secrets e um único workflow. Não gere outra chave.
- O download real e a compilação Flutter continuam pendentes: ambiente local sem DNS externo e sem Flutter. Testes sintéticos não substituem a conferência editorial integral das traduções.

## Alteração alpha.4 — APKs por arquitetura
- Um único workflow publica quatro APKs assinados: `universal`, `arm64-v8a`, `armeabi-v7a` e `x86_64`. Não é necessário instalar mais de um. O universal contém as três ABIs.
- Primeiro compila o universal e depois as três variantes com `--split-per-abi`. Os APKs compartilham ID, versão, código de versão e chave de assinatura, adequados à distribuição direta pelo GitHub. A propriedade Gradle `force-version-code-ignoring-abi=true` desabilita os incrementos de código por ABI.
- Antes da publicação, verifica as bibliotecas nativas de cada APK, a assinatura, o ID, a versão e o código de versão. SHA256SUMS.txt contém os quatro arquivos, com caminhos relativos.
- Mantidos SDK 36, secrets, textos bíblicos e interface. O tempo limite do job passou de 35 para 60 minutos para comportar a compilação adicional.
- Validação local: testes Python do conversor e do verificador de APKs, sintaxe Bash, estrutura YAML. A compilação real e instalação Android permanecem pendentes por falta de Flutter/SDK no ambiente local.

## Alpha.5 — atualizador e Gemini
- Atualizador por GitHub Releases com seleção por ABI e validação nativa de assinatura.
- Gemini com chave no Android Keystore, explicação de trechos e áudio WAV via Interactions API.

## Alpha.6 — modelos econômicos (01/12/2026)
- Texto padrão: `gemini-3.1-flash-lite`; áudio: `gemini-3.8-flash-lite-tts`. O 2.5 Flash-Lite permanece configurável manualmente, pois o acesso é restrito a usuários antigos.
- Migração única dos identificadores padrão anteriores; escolhas diferentes, voz e chave permanecem intactas. Os modelos continuam editáveis e há botão para restaurar os econômicos.
- Respostas limitadas a 1024 tokens de saída, raciocínio MINIMAL para 3.1/3.5 Flash-Lite e thinkingBudget 0 para 2.5 Flash-Lite. Sem busca externa nem troca automática para modelos caros.
- Referências oficiais: https://ai.google.dev/gemini-api/docs/pricing e https://ai.google.dev/gemini-api/docs/deprecations.
- Geração de áudio continua opcional; TTS local não usa tokens. Preços e cotas podem mudar.
- Testes Dart de migração e configuração adicionados; execução Flutter e testes reais de API pendentes.

## Alpha.7 — Gemini 3.5 Flash-Lite
- Novo padrão de explicação: `gemini-3.5-flash-lite`, com `thinkingLevel: MINIMAL` e limite de 1024 tokens de saída.
- Migração única de `gemini-3.1-flash-lite` para o novo padrão, inclusive quando a migração v6 já ocorreu. Preserva outras escolhas feitas após a v6, a voz e a chave local; instalações anteriores à v6 também recebem a migração de áudio original. O 3.1 pode ser selecionado manualmente depois da migração.
- Áudio padrão permanece `gemini-3.8-flash-lite-tts`; TTS Android continua disponível. Nenhuma troca automática por modelos mais caros.
- Documentação oficial consultada: https://ai.google.dev/gemini-api/docs/pricing e https://ai.google.dev/gemini-api/docs/thinking. Plano pago 3.5 Flash-Lite: US$ 0,30/1M entrada e US$ 2,50/1M saída (incluindo raciocínio); modalidade gratuita sujeita a cotas.
- Testes Dart adicionais para atualização da v6 e preservação de escolhas. Execução Flutter e chamadas reais da API pendentes.


## Alpha.8 — ações de versículos compactas
- Seis ações em uma única linha, com ícones e legendas curtas em larguras suficientes. Em telas menores ou com texto ampliado, usa somente ícones com tooltips; em janelas muito estreitas, permite rolagem horizontal sem reduzir alvos de toque abaixo de 48 dp.
- Espaçamento vertical reduzido e cores de destaque menores, com identificação por tooltip. Preservados os seis callbacks, a seleção múltipla e os destaques.
- Corrigida a versão desatualizada exibida nos Ajustes.
- Testes de widget para dimensões, acionamento e acessibilidade por tooltip, executados pelo workflow. Compilação e testes Flutter ainda pendentes localmente.

## Alpha.9 — central de atualizações
- Ajustes → Central de atualizações: versão instalada, build, ABI, última consulta, versão disponível, tamanho, notas, progresso, velocidade e estimativa de tempo.
- Consulta automática padrão ligada, intervalo de 6 horas (opções 1/6/12/24 h); download automático desligado por padrão, opcional, usando qualquer conexão disponível. Instalação sempre depende da confirmação do usuário no Android.
- Baixar, pausar, continuar e remover; arquivos parciais e metadados persistidos no armazenamento privado. Se o servidor não aceitar Range e responder 200, reinicia o download. Pausa/remoção manual impedem novo download automático da mesma release.
- Transferências continuam ao sair da central enquanto o processo está vivo; sem serviço foreground/WorkManager nesta versão, não garantimos continuidade com app encerrado.
- APK escolhido por ABI; validação de tamanho, código de versão, pacote, certificados e SHA-256 quando presente na API do GitHub. Verificação nativa em thread separada.
- Nenhum secret novo; quatro APKs e SDK 36 mantidos. Flutter e Android não disponíveis localmente; testes Dart/Kotlin e download real dependem do CI/dispositivo.

## Alpha.10 — AL Sistemas Core
- Nova tela Sobre e apoio em Ajustes e na tela inicial. Contatos, Pix voluntário, compartilhamento, apoiadores, catálogo, avisos, histórico, licenças e atualização de informações.
- Boas-vindas/atualização sem repetição por instalação/build, restritas à tela inicial; preferência de silêncio para avisos opcionais.
- Contrato e integração futura: [docs/AL_CORE.md](docs/AL_CORE.md). Sem endpoint configurado, os recursos institucionais locais funcionam offline.
- Pix fixado localmente; QR Code, Copia e Cola e política de privacidade não são simulados. Sem API real, mural e catálogo remoto vazios.
- Mantidos SDK 36, quatro APKs, leitura, Gemini, TTS, assinatura e atualizador. Flutter/Android não disponíveis neste ambiente; testes Dart e compilação dependem do workflow.

## Alpha.11 — Gemini integrado à leitura
- Narração Gemini iniciada na barra do capítulo ou pela seleção de versículos; geração e reprodução na própria leitura, com pausa, busca temporal, saltos de 10 s, compartilhamento da parte e cancelamento local.
- Destaque e rolagem automática aproximados pelo tamanho dos versículos e posição real do MediaPlayer; não são timestamps fornecidos pela IA. Capítulos extensos são divididos em blocos, sem cortar versículos.
- Cache WAV por SHA-256 do texto, modelo, voz e versão da instrução; até 24 arquivos/64 MiB, com prioridade para o mais recente. Cache pode ser removido pelo Android. Não é necessário enviar novamente o texto para reproduzir um áudio em cache.
- Explicações em diálogo temático e rolável, com fechar, copiar, compartilhar e ouvir pela voz offline do aparelho. Fechar durante geração não cancela a requisição já enviada.
- Ajustes > Gemini > Uso e diagnóstico: últimas 50 operações, metadados de tokens quando enviados pela API, tempo, modelo, tamanho, cache e falhas. Não equivale ao consumo global da conta; acesso ao AI Studio para consulta.
- Sem dependências novas. Mantidos AL Sistemas Core, modelos personalizados, assinatura, SDK 36 e workflow único.

Validação local da alpha.11: 13 testes Python aprovados; estrutura dos delimitadores Dart/Kotlin, YAML, Bash, JSON e versão verificada. Novos testes Dart em `test/gemini_reader_test.dart` (timeline, segmentação, métricas, cancelamento e histórico) ainda não executados por ausência do Flutter/SDK Android.


## Alpha.12 — correção do release 11
- O log do GitHub Actions confirma sucesso na preparação do SDK 36, assinatura, traduções e dependências. O job parou no `flutter analyze --no-fatal-infos` com 1 warning de importação não utilizada em `test/gemini_reader_test.dart` e 8 informações de depreciação de `material.dart`; os testes Flutter e o build não chegaram a executar.
- Removida a importação não utilizada. Mantido o Flutter 3.50.0 e o controle de warnings/erros no workflow. As informações de depreciação não exigem migração imediata para corrigir esta falha.
- Corrigidos testes institucionais que dependiam da versão atual em cenários históricos; o build padrão dos testes acompanha `sourceBuild`. Atualizadas notas locais de release e o portal oficial para https://alsistemas.iguatama.online.
- Validação local: 13 testes Python, JSON/YAML, sintaxe Bash e consistência da versão. Flutter e SDK Android indisponíveis; análise Dart, testes Flutter e APK precisam ser validados em nova execução do CI.

## Alpha.13 — correção do release 12
- O release 12 passou na análise Flutter (8 infos de depreciação), mas parou nos testes: 32 passaram e 1 falhou em `test/al_core_test.dart:66` (`Uai Bíblia` não encontrado).
- O teste anterior reutilizava a mesma árvore e navegava até o mural nos dois temas; a posição de rolagem preservada é uma causa provável. Agora há um teste independente por tema, com verificação da luminosidade real, identificação e versão do app, navegação para o mural vazio, retorno e rolagem explícita para o cabeçalho.
- Mantidas as funcionalidades e o workflow com análise e testes obrigatórios. Nenhuma dependência adicionada. Versão `0.1.0-alpha.13+13`.
- Verificação local: 13 testes Python e estrutura/versão/ZIP; Flutter e SDK Android indisponíveis. A execução da nova suíte (34 testes esperados) e a geração dos APKs ainda devem ser confirmadas no CI.


## Alpha.14 — leitura e explicações Gemini
- Barra com sete ações identificadas: Versão, Offline, Gemini, Explicar, Texto, Comparar e Fundo. Ícones acima dos rótulos, estado ativo e rolagem horizontal em telas estreitas ou fontes ampliadas.
- Explicar usa o capítulo inteiro ou os versículos selecionados; o player também permite explicar o trecho narrado. A narração é interrompida ao abrir a explicação, preservando o capítulo e evitando sobreposição de vozes. Bloqueio de diálogos duplicados.
- Pop-up com margem externa de 12 dp, interna de 14 dp, cabeçalho com referência, conteúdo rolável e ações fixas. Títulos, negrito, itálico, listas, citações e divisores Markdown comuns são renderizados localmente; cópia, compartilhamento e TTS usam texto limpo. Sem HTML ou renderização remota; não é um interpretador Markdown completo.
- Player com barra de progresso mais baixa e ações adaptáveis. Diagnóstico de uso continua nos ajustes; modelos, cache e atualizador preservados.
- Versão `0.1.0-alpha.14+14`, sem novas dependências. Novos testes de formatação e barra (6 cenários) aguardam Flutter/CI; validação local Python e integridade do ZIP. Não houve compilação Flutter/Android neste ambiente.

## Alpha.15 — refinamento da leitura
- Texto abre painel próprio, com prévia e restauração; ajustes gerais permanecem na engrenagem. Preferências persistem localmente.
- Comparação usa apenas traduções instaladas, apresenta as duas identificadas, permite inversão e layout vertical/lado a lado (vertical automático em largura inferior a 300 dp na área de conteúdo).
- Notas atuais formatadas no aviso e atualizador. Histórico anterior em `docs/release-history.md` (asset offline) e GitHub. Notas armazenadas originais são preservadas.
- Versão `0.1.0-alpha.15+15`; sem dependências novas. Flutter/Android SDK indisponíveis no ambiente local; build e testes Dart pendentes.

## Alpha.16 — Início e apoio
- Versículo diário por data local, com referências temáticas selecionadas no texto da tradução ativa. Sorteio de toda a Bíblia offline, com exclusão recente de melhor esforço. A troca manual não altera o versículo diário.
- Atalhos para Antigo/Novo Testamento, temas, histórico e sorteio. Favoritos, compartilhamento e explicação a partir do cartão.
- Atividade local: capítulos distintos abertos, dias de acesso à leitura e favoritos existentes. Não mede leitura concluída; começa nesta versão, sem inventar histórico anterior. Histórico recente limitado a 100 capítulos.
- Pop-up de apoio compacto com cópia do Pix no cartão e quatro ícones de ação. Dados de pagamento locais preservados.
- Planos de leitura, metas e devocionais ficam para próxima etapa.
- Flutter/Android SDK indisponíveis localmente; testes Dart e compilação pendentes.

## Alpha.17 — planos e devocional offline
- Acesse o cartão Plano de leitura na tela inicial. Selecione um plano e meta de 1 a 10 capítulos por dia (padrão 3), abra a próxima leitura ou consulte todos os capítulos.
- Marque a leitura no fim do capítulo ou no painel de planos; desfaça quando necessário. O progresso é compartilhado entre planos e traduções, com identificação estável de livro/capítulo. A meta conta capítulos confirmados pela primeira vez no dia, não visitas nem releituras. A sequência considera hoje ou ontem, sem perder a contagem antes da leitura do dia.
- O devocional reutiliza o versículo diário e perguntas fixas de reflexão. Nenhum texto bíblico ou interpretação gerado por IA, nenhuma nova requisição de rede.
- Os dados ficam em SharedPreferences (`reading_plan_v1`, schema 1); não há sincronização entre dispositivos. As visitas antigas não são convertidas em leituras confirmadas.
- Quatro novos testes Dart de lógica preparados; 13 testes Python executados localmente. Flutter analyze, Flutter test e build Android pendentes no CI. SDK 36, workflow e APKs preservados.

## Alpha.18 — correção da análise Dart
- Logs do release 17: três erros em `lib/main.dart:333` (`expected_token` e dois `expected_class_member`), provocados por um parêntese excedente no método `homeShortcut`. As 14 informações de depreciação não são fatais.
- Reescrito somente o método em formato multilinha, preservando os widgets e parâmetros. Os planos de leitura e demais funcionalidades da alpha.17 permanecem intactos.
- Versão `0.1.0-alpha.18+18`. Workflow, dependências, assinatura, SDK 36 e quatro APKs preservados. Testes Python e verificações estáticas locais; Flutter analyze, Flutter test e compilação ainda dependem do CI.

## Alpha.19 — estudo e pesquisa offline
- Em Salvos, filtre Todos, Favoritos, Anotações e Destaques; busque por texto ou nota e selecione a cor dos destaques. O menu de cada registro permite editar notas ou remover separadamente o favorito, destaque e anotação.
- Em Favoritos, crie, renomeie e exclua pastas; pelo menu de versículo ou registro, adicione a uma ou várias pastas (uma seleção por operação). Retirar de uma pasta não remove o favorito; excluir pasta mantém os registros. Remover favorito limpa suas associações de pasta.
- Anotações permanecem associadas à tradução e referência originais. A edição em lote alerta sobre notas diferentes; a exclusão requer confirmação. Não há envio de notas à IA nem sincronização remota.
- Busca por frase ou todas as palavras completas, com acentos ignorados, filtros por testamento/livro, referência por nome ou código do livro (ex.: João 3:16, JHN 3:16-17) e 200 resultados iniciais, expansíveis. Cache da última consulta e debounce de 300 ms evitam buscas redundantes. A busca percorre a tradução ativa localmente; a precisão depende da numeração da edição.
- A organização usa `study_folders_v1` (JSON schema 1) separado de `saved`, `marks` e `notes`. Não reescreve o formato dos registros legados; dados inválidos de pastas são ignorados. Sem dependência nova.
- Seis testes Dart de lógica preparados em `test/study_library_test.dart`. Testes Python e verificações estáticas executados localmente; análise Dart, testes Flutter, compilação e validação visual em aparelho dependem do CI.

## Alpha.20 — backup e restauração
Em Ajustes → Backup e restauração, exporte o arquivo JSON para uma pasta de sua escolha. No novo aparelho, instale as traduções desejadas, selecione o arquivo e confira a prévia antes de confirmar. A importação substitui os dados incluídos; exporte os dados atuais primeiro se quiser guardá-los. A restauração recarrega a interface sem reiniciar o app. Sem armazenamento amplo, novas dependências ou envio automático à internet. O JSON não é criptografado; guarde em local seguro. Limite de 4 MiB. Chave Gemini, configurações de modelos Gemini, traduções baixadas, áudios, logs e atualizações não são exportados. A recuperação de falhas é de melhor esforço, não uma transação atômica de disco. Veja `docs/BACKUP.md`.

## Alpha.21 — Pesquisa bíblica aprimorada

- Busca offline por frase, todas/qualquer palavra ou início de palavras; acentos e pontuação não impedem a correspondência. Relevância prioriza quantidade de termos encontrados e a frase completa, com desempate em ordem bíblica (não é busca semântica).
- Aceita `Jo 3:16`, `Sl 23.1`, `1Co13:4-7` e referências completas. `Jo` significa João; para Jó, digite `Jó` ou `JOB`. Referências respeitam o escopo selecionado e incluem intervalos unidos nas traduções.
- Painel de filtros, histórico de até 12 consultas efetivamente submetidas ou usadas, sugestões, destaque visual e ações nos resultados. O histórico é local, pode ser apagado e não integra o backup. Apenas a ação explícita de explicar utiliza Gemini.
- Índice em memória de uma tradução por vez, construído sob demanda na primeira busca textual. Ainda não há medição em aparelhos; a primeira construção é síncrona.
- `docs/SEARCH.md` descreve o funcionamento e a matriz de testes. Análise Flutter e testes Android aguardam CI.

## Alpha.22 — refinamento visual da pesquisa
- `lib/search_ui.dart`: campo arredondado com histórico e sugestões integrados, exclusão individual, grade de seis assuntos (3 colunas em telas normais, 2 em telas estreitas ou fonte ampliada), catálogo de 18 termos, referências alinhadas e indicador offline discreto.
- `lib/main.dart`: controle de foco, painel limitado à altura disponível, fechamento ao confirmar ou sair, filtro ativo destacado e resultados preservados. Histórico mantém a mesma chave local e não aparece fora do campo.
- `lib/study_library.dart`: sugestões de referências válidas pelos livros instalados e vocabulário local do índice para completar a última palavra (normalizado sem acentos), sem consulta remota. A primeira indexação continua síncrona e tem custo adicional de memória; sem benchmark em aparelho. Catálogo inicia pesquisa lexical, não semântica.
- `test/search_test.dart`: atualização do teste da tela inicial e três cenários adicionais de referência, completamento e foco/histórico. Sem alteração de dependências, SDK 36 ou workflow. Flutter analyze/test e compilação ainda dependem do GitHub Actions; validar aparência em aparelho, com teclado, fontes ampliadas e tema escuro.
