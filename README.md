# opencode-template

Kit para codar com IA: scaffold de projeto novo, kit mínimo por projeto e uma configuração global compartilhável (agentes, skills e comandos) que serve ao opencode e ao Claude Code a partir dos mesmos arquivos em [`global/`](global/).

## Por ferramenta

| Ferramenta | Instalação | Guia |
|---|---|---|
| opencode | `./global/install.sh` | [docs/opencode.md](docs/opencode.md) |
| Claude Code | `claude plugin marketplace add pauloborgesccb/opencode-template` e `claude plugin install kit-global@opencode-template` | [docs/claude-code.md](docs/claude-code.md) |

Para uma ferramenta nova, crie `docs/<ferramenta>.md` e adicione uma linha nesta tabela.

## Catálogo do kit global (`global/`)

**`global/agents/`**, cada um com trava de escrita:

| Agente | Responsabilidade (dono único) |
|---|---|
| `revisor` | O pedido foi cumprido? Compara requisito a requisito, veredito APROVADO/REPROVADO |
| `tester` | Funciona de verdade? Dono exclusivo da execução de testes (suíte, manual, e2e) |
| `qualidade` | Lint, tipos e análise estática do que mudou (não roda testes) |
| `arquiteto` | Modo ORIENTAR (antes: onde criar, o que imitar, o que reutilizar) e REVISAR (depois: conformidade) |
| `skill-gen` | Lê o projeto e gera as skills que faltam em `.opencode/skills/` ou `.claude/skills/` (só escreve lá) |

Fluxo: mudança pequena (1-2 arquivos) implementa direto e valida com `tester`; mudança média/grande consulta `arquiteto` antes e valida com `revisor` → `tester` → `qualidade` → `arquiteto` depois.

**`global/skills/`**, padrões por stack e fluxos de trabalho (carregadas quando a tarefa bate com a descrição):

| Skill | Base |
|---|---|
| `ionic` | Ionic React + Vite + Capacitor + Rematch (arquitetura superapp-sicar) |
| `nextjs` | Next 16 App Router + next-auth + RHF/zod + Tailwind 4 (arquitetura santander-solar-front) |
| `nestjs` | NestJS 11 + TypeORM + PostgreSQL + Liquibase, módulos em português (arquitetura santander-solar-api) |
| `java-spring` | Hexagonal por usecase em fatias verticais (arquitetura lyra), modernizada para Spring Boot 4+ |
| `angular` | Angular 22+: signals, zoneless, standalone, Signal Forms |
| `fastapi` | Pydantic v2, SQLAlchemy 2, router por domínio, DI com Depends |
| `version-managers` | nvm, pyenv e sdkman em Linux, macOS e Windows: descoberta do ambiente, ativação em shell não interativo e alternativas nativas por SO |
| `browseros-neo` | Browser real dedicado a agentes (BrowserOS neo via MCP): logins vivos, perfil persistente, loop snapshot→act→verify. Skill da comunidade, em inglês |
| `fluxo-pull-request` | Pull request só no final, só com ordem explícita e sempre perguntando antes; review local (`review-ia-local`) obrigatório antes. Evita gastar CI e créditos de review por IA com PR aberto cedo |
| `regras-de-resposta` | Regras permanentes de concisão, precisão e formato para todas as respostas (teto de 2.000 caracteres, sem U+2014, direto ao ponto) |
| `auditoria-pre-publicacao` | Conformidade antes de publicar: privacidade, LGPD, cookies, acessibilidade WCAG 2.2 AA, transparência comercial. Checklist de 17 requisitos e parecer final. Só roda sob pedido explícito |
| `auditoria-seguranca-dast` | Varredura dinâmica de segurança em alvo local com OWASP ZAP, Nuclei e Nmap, mais testes manuais com curl e relatório em PDF por severidade. Traz `scripts/` próprios. Só roda sob pedido explícito |
| `publicar-lojas-capacitor` | Publicação automática nas lojas em apps Capacitor (padrão validado no AoVivinho): tag `v*` publica Android na faixa interna e iOS no TestFlight; push em branch não faz nada. Traz `templates/` (workflows, Fastfiles, Matchfile, scheme) com placeholders `{{BUNDLE_ID}}`/`{{TEAM_ID}}`/`{{ORG}}`/`{{CERT_REPO}}`. Uso: no projeto Capacitor, peça "configure a publicação automática nas lojas" e informe bundle id, org, repo de certificados e Team ID; o agente monta arquivos e workflows e te passa o checklist de contas/secrets (guia narrativo em `contrictor/docs-uteis/README-CI.md`) |
| `adicionar-ads-capacitor` | Monetização por anúncios (AdMob, banner + intersticial) em apps Capacitor (padrão validado no AoVivinho): builds `*:dev` servem anúncios de teste e `*:prod` servem reais via `VITE_ADMOB_TESTING`; premium não vê anúncio. Traz `templates/` (ads.ts, config e snippets de manifest/plist) com placeholders dos IDs. Uso: no projeto Capacitor, peça "adicione anúncios com AdMob"; o agente instala o plugin, monta serviço/config/scripts e pode criar o app e os blocos na conta AdMob pelo BrowserOS neo (guia narrativo em `contrictor/docs-uteis/README-ADS.md`) |
| `observabilidade-rancher-signoz` | Observabilidade completa em cluster Kubernetes/Rancher com SigNoz (padrão validado em dois clusters na DigitalOcean): agente OTel por node (log de todo pod mais métrica de node, pod e container), coletor de estado do cluster, receivers de Postgres, Redis, RabbitMQ e Nginx, três dashboards prontos e alerta no Telegram (watchdog de réplica e de disco por CronJob, mais regras do SigNoz entregues por um relay). Instrumentação por stack: Node/NestJS (`--require`), Java (`-javaagent`, sem tocar no código), Python (`opentelemetry-instrument`) e front Angular ou React atrás de Nginx. Traz `assets/` (cinco manifestos, `tracer.js`, dashboards e alertas em JSON) e `scripts/` (`verificar.sh` levanta o que já existe no cluster; `exportar-signoz.sh` versiona dashboards e alertas que hoje só vivem dentro do produto). Uso: peça "monta a observabilidade nesse cluster", "não tenho log nesse projeto" ou "quero alerta no Telegram quando cair"; o agente roda `verificar.sh` antes de instalar qualquer coisa, sobe o agente de node (maior ganho e não encosta em código), depois estado do cluster, serviços de apoio, aplicação e por fim dashboards e alertas. Documenta as armadilhas que fazem a observabilidade existir e não mostrar nada: endpoint OTLP com sufixo duplicado, SDK nunca carregado pelo `CMD`, heap descasado do limit do pod e ausência de agente coletando `stdout` |
| `criar-cards-jira-browseros` | Criação e organização de issues no Jira Cloud pelo BrowserOS neo: as chamadas REST saem de dentro da página do Jira com o cookie da sessão já autenticada, então **não precisa de API token**. Cobre épico, história, tarefa e bug, com descrição em ADF (traz `scripts/md-para-adf.js`, que converte Markdown no formato que a API v3 aceita no campo `description`), responsável, label, prioridade e ordem no board, mais mover, converter e reordenar o que já existe. O fluxo é deliberadamente travado: pergunta antes, levanta a configuração real do projeto (tipos de issue, campos obrigatórios, board), apresenta a lista para aprovação e só então cria, conferindo e relatando no fim. Uso: peça "cria os cards no Jira", "abre as demandas no board" ou "coloca em ordem de prioridade"; exige o MCP `browseros-neo` ligado e o Jira já logado nele |
| `padronizar-fluxo-github` | Instala o fluxo de desenvolvimento inteiro nos repositorios de uma organizacao do GitHub (padrao validado em 14 repositorios de duas organizacoes): branch `<CHAVE-JIRA>/<base>/<pessoa>/<assunto>` validada na CI, titulo de pull request e conventional commit obrigatorios, portao de lint, tipos, build e teste, **code review por IA via OpenRouter** com um comentario inline por achado, branch de promocao gerada por workflow, `Related to <CHAVE>` escrito sozinho na descricao, card do Jira mudando de coluna no merge e **tag de release calculada por semver** a partir do tipo do card. A logica vive num repositorio central por organizacao, e cada repo recebe so tres arquivos finos. Traz as dezessete armadilhas que custaram caro na implantacao, da permissao padrao da organizacao ao `tsc` de terceiro que o npm instala no lugar do compilador. Uso: peca "leva esse fluxo para a org X" |
| `html-para-pdf-com-gotenberg` | Geração de PDF no servidor por conversão de HTML, com o Gotenberg como serviço próprio em Kubernetes (padrão validado no certificado de curso da Magnífica): imagem `gotenberg/gotenberg:9.11.0-chromium` em repositório só de CI, `ClusterIP` **sem ingress** e `--chromium-deny-list=.*`, porque conversor de HTML exposto na internet é pedido de SSRF. Traz o consumo pronto em NestJS (provider que lê a configuração no boot e expõe só `gerarDeHtml`, sem citar o motor) e em Java/Spring (`RestClient` multipart com timeout de leitura). Documenta as cinco armadilhas que só aparecem depois de subir: o multipart identificado pelo **filename** `index.html` e não pela chave do campo (400 sem motivo), `preferCssPageSize` sem o qual o `@page` do CSS é ignorado e o PDF sai em Letter, HTML que precisa ser autocontido porque imagem e fonte externas não carregam **e não dão erro**, timeout do cliente obrigatoriamente menor que o `--api-timeout` do serviço, e validação em três camadas (status, `content-type`, assinatura `%PDF-`) porque 200 não garante PDF. Uso: peça "gera o PDF do certificado", "troca o Puppeteer por Gotenberg" ou "o PDF está saindo sem a logo" |

**`global/commands/`**:

| Command | O que faz |
|---|---|
| `/entregar <tarefa>` (no Claude Code, `/kit-global:entregar`) | Implementa com loop de correção: verifica (typecheck → build → testes → execução real), corrige e repete até passar (máx. 5 ciclos), depois valida com `revisor` e `tester`. Essencial com modelos locais, que tendem a entregar sem iterar |

## Benchmark de modelos locais

A pasta [`bench/`](bench/) traz o harness para medir se um modelo local serve como agente, os resultados e as lições. Ver [bench/README.md](bench/README.md).
