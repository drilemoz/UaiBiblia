# AL Sistemas Core — contrato JSON v1

Identificador estável: `br.com.uai.uai_biblia` (ID Android). O Core não depende do leitor bíblico, Gemini ou atualizador: `config.dart` contém contrato e padrões; `controller.dart` contém cache, comunicação e regras de avisos; `ui.dart` contém componentes Material e uma ponte de ações injetável. A adaptação a outras plataformas troca a ponte e a persistência conforme necessário.

## Portal e configuração

Portal institucional: https://alsistemas.iguatama.online. Não há endpoint presumido. Configure `AL_CORE_ENDPOINT` (variável do repositório GitHub Actions, não secret) com URL HTTPS do documento JSON quando o portal tiver API oficial. Também pode ser passado por `--dart-define=AL_CORE_ENDPOINT=...`. `AL_CORE_PRIVACY_URL` é opcional. `UPDATE_REPO` existente define os links do GitHub. A API deve responder GET 200 UTF-8, sem autenticação administrativa, sem redirecionamento e com até 512 KiB. O app não envia leituras, favoritos, anotações, chaves Gemini nem identificadores pessoais. A verificação automática acontece em primeiro plano, a cada 24h após sucesso, com espera de 1h após falha; manual respeita intervalo mínimo de 1 minuto. Enquanto o processo estiver ativo, timer de 15 min e retorno ao app acionam verificação de vencimento. Não usa serviço persistente com app fechado. Timeout total 15s, cache persistente e proteção contra regressão de configVersion.

## Contrato

Veja `al-core.example.json`, sem registros fictícios. Os 11 campos de nível superior são obrigatórios; campos novos podem ser adicionados. `schemaVersion` inteiro = 1, `configVersion` inteiro não negativo e crescente, `updatedAt` ISO 8601 com fuso explícito. `organization`, `developer`, `contacts`, `donations`, `appConfig`, `preferences` são objetos. `supporters`, `applications`, `announcements` são listas (até 500 registros cada). IDs estáveis, não recicláveis. Valores de data usam ISO 8601.

- `organization`, `developer`, `contacts`: identidade oficial, independente de app. Nesta versão o cliente usa os dados locais confiáveis, mesmo quando a API tenta modificá-los.
- `donations`: `enabled`, `pixKey`, `pixKeyType`, `qrCode` e `copyPaste`. QR e código EMV são nulos até serem fornecidos e verificados por canal confiável. Nenhuma alteração remota de pagamentos será aceita sem verificação criptográfica futura; QR Code de URL/e-mail não é Pix. Nunca contabilizar cópia como doação.
- `supporters[]`: `id`, `authorized` (booleano obrigatório), `anonymous` (booleano obrigatório), `name` (somente autorizado e não anônimo), `message` opcional, `date` ISO 8601 opcional, `dateAuthorized` booleano opcional, `appIds` lista opcional (vazia = geral). Nunca enviar valores, dados bancários ou nomes de anônimos. Cliente descarta registros não autorizados e reduz campos armazenados.
- `applications[]`: `id`, `name`, `description`, `platform`, `version`, `url`, `downloadUrl`, `iconUrl` (opcionais exceto ID e nome). Links HTTPS sem credenciais/portas; ícones remotos apenas do host do portal. Nunca baixa APK automaticamente pelo catálogo.
- `announcements[]`: `id`, `title`, `message`, `priority` (`low`, `normal`, `high`), `publishedAt`, `expiresAt` opcional, `appIds` opcional, `minVersion` e `maxVersion` semver opcionais (inclusivos), `url` HTTPS opcional, `type` textual opcional (informação, novidade, lançamento, manutenção, importante, problema conhecido, correção, apoio, divulgação), `dismissible` booleano, `frequency` (`once`, `daily`, `weekly`). Leitura, última exibição e dispensa são locais, não enviadas ao portal. Avisos podem ser fechados mesmo quando não dispensáveis; nenhum bloqueia o uso. Prioridade não obriga exibição imediata.
- `appConfig`: mapa indexado pelo ID estável, `welcomeEnabled`, `announcementsEnabled` booleanos opcionais (padrão true), `welcomeMessage` opcional (mensagem adicional à local). `preferences`: reservado para parâmetros comuns, atualmente intervalo local 24h e lembretes de doação desligados. A preferência individual de silêncio é local e prevalece. Não há lembrete automático de doação separado.

## Segurança

HTTPS, certificado do sistema, redirecionamentos desativados na API, limites de tamanho, validação estrutural, rejeição de links com esquemas perigosos, sem código executável. Não há assinatura digital nesta versão: identidade, contatos e pagamentos são exclusivamente locais. O endpoint deve ser controlado pelo desenvolvedor; não publique conteúdo sensível ou instruções alternativas de pagamento. Antes de permitir alterações de pagamentos, definir envelope assinado, chave pública embutida, rotação segura, versão monotônica e validação de integridade; nunca aceitar apenas um checksum fornecido pela mesma resposta.

## Integração do atualizador

A versão e build efetivos vêm de `device` na ponte Android. O atualizador salva notas com versão e build da release baixada/instalada. Na inicialização o Core também lê os metadados legados antes da limpeza e preserva notas da versão instalada. Se não houver notas usa as notas locais apenas se correspondem à versão atual. O GitHub publica notas reais do arquivo `docs/release-notes.md`. Em migração da alpha.9 o build anterior pode não estar registrado, então é mostrado como não registrado, sem presumir versão anterior. As próximas atualizações mantêm o build anterior no marcador local. Boas-vindas e atualização são mutuamente exclusivas; apenas um aviso por vez, na página inicial em foreground, fora de operações e rotas modais. Preferências e cache ficam em SharedPreferences, com prefixo `al_core_`.

### Apresentação das notas (alpha.15)
O aviso de atualização renderiza as notas da versão instalada com o formatador local, sem marcadores Markdown crus. `currentReleaseNotes` separa os blocos históricos explicitamente identificados dos releases legados; as notas originais armazenadas não são alteradas. `docs/release-notes.md` passa a conter somente a versão atual para publicação no GitHub. O histórico anterior acompanha o aplicativo como `docs/release-history.md`, acessível pela tela Sobre e pelo botão Histórico do aviso, com link para os releases oficiais.

### Apoio compacto (alpha.16)
Chave Pix local com cópia inline, compartilhamento, site, WhatsApp e mural em uma linha de ícones com tooltips. QR e código copia e cola não são exibidos quando indisponíveis.
