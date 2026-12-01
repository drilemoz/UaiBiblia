# Uai Bíblia — 0.1.0-alpha.10

Leitor bíblico Android em Flutter. App ID: `br.com.uai.uai_biblia`. Android compile/target 36, min 24. Flutter 3.50.0, Java 17.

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

## Alpha.10 — central Gemini e áudio
- Ajustes Gemini em página própria, com colar/mostrar chave, tutorial expansível e link oficial, modelos econômicos, retorno visível do teste e confirmação para remoção. O teste valida metadados dos modelos e geração real de texto; não confirma a cota de áudio.
- Ícone de voz Gemini ao lado do TTS offline na barra de leitura. Seleção múltipla ou capítulo atual, com confirmação explícita antes de gerar (limite existente de 12.000 caracteres). Mantida a ação do versículo.
- Explicação em tela própria rolável, original expansível, cópia, detalhes da geração, tokens quando informados.
- Áudio em tela própria, tempo de geração, voz, modelo, duração WAV, tamanho, reprodução/pausa/retomada/parada, busca de posição e compartilhamento. Arquivo continua temporário; somente o último áudio é mantido.
- Erros HTTP 429 e 402 distinguidos, link para limites/faturamento, espera conforme Retry-After ou RetryInfo quando fornecidos. Sem estimativa inventada de saldo e sem repetição automática cobrada.
- SDK 36, secrets, quatro APKs e central de atualizações preservados. Testes Dart e Kotlin dependem da compilação no CI; testes Python locais não validam o Gemini.
- Fontes: https://ai.google.dev/gemini-api/docs/troubleshooting e https://ai.google.dev/gemini-api/docs/rate-limits.
