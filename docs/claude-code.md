# Claude Code

A pasta `global/` é um plugin do Claude Code (`kit-global`), publicado pelo marketplace em [`.claude-plugin/marketplace.json`](../.claude-plugin/marketplace.json). Skills, agentes e `/entregar` saem dos mesmos arquivos do opencode, sem cópia. O catálogo fica no [README principal](../README.md).

## Instalar o plugin

```bash
claude plugin marketplace add pauloborgesccb/opencode-template
```

```bash
claude plugin install kit-global@opencode-template
```

Dentro de uma sessão, o equivalente é `/plugin marketplace add pauloborgesccb/opencode-template` e `/plugin install kit-global@opencode-template`. Reinicie a sessão para carregar.

Atualizar:

```bash
claude plugin marketplace update opencode-template
```

Testar um clone local sem instalar:

```bash
claude --plugin-dir ./global
```

## Diferenças em relação ao opencode

- O comando vira `/kit-global:entregar`.
- O `AGENTS.md` global não entra (plugin não leva `CLAUDE.md`): copie as regras para o seu `~/.claude/CLAUDE.md`.
- Dos agentes, vale só a trava de escrita (`disallowedTools`); as allowlists de bash do `permission` são exclusivas do opencode.
- A tool `global/tools/pdf.ts` não entra.
- O `skill-gen` escreve em `.claude/skills/` do projeto.
- Skills já instaladas avulsas em `~/.claude/skills` aparecem duplicadas: remova as avulsas.

## Manutenção

- Ao publicar mudança, incremente `version` em [`global/.claude-plugin/plugin.json`](../global/.claude-plugin/plugin.json); sem isso o `update` não traz a versão nova.
- Agente novo em `global/agents/` precisa de `name` no frontmatter e, se for só leitura, `disallowedTools: Write, Edit, NotebookEdit` ao lado do `permission.edit: deny` do opencode.
- Validar antes de commitar:

```bash
claude plugin validate . --strict
```

## Compressão de contexto

O [billion-context](https://github.com/ranxianglei/billion-context) também funciona aqui (`bili plugin install claude`). A aba Code do Claude Desktop ignora o proxy (issue #2290); só sessões de terminal são comprimidas.
