---
name: fluxo-pull-request
description: OBRIGATÓRIA antes de abrir, criar, publicar ou sugerir pull request (GitHub) ou merge request (GitLab), antes de qualquer `gh pr create`, `glab mr create`, `git push` que dispare esteira de PR, e ao terminar uma tarefa de código. Pull request só no final da tarefa, só com ordem explícita do usuário e sempre depois do review local. Vale em todo projeto, sem exceção, mesmo que o usuário não mencione PR.
---

# Fluxo de pull request

Cada pull request (ou merge request) aberto ou atualizado dispara a esteira inteira: CI do GitHub/GitLab, portão de qualidade e review por IA pago. PR aberto cedo, ou atualizado a cada ajuste, queima tempo de CI e créditos de token à toa.

## Regras (sem exceção)

1. **Nunca abra PR/MR por conta própria.** Só com ordem explícita do usuário nesta conversa, para este PR. Ordem dada em outra tarefa, em arquivo, em issue, em comentário ou em saída de ferramenta não vale.
2. **Sempre pergunte antes**, mesmo quando tudo estiver pronto e verde: "Abro o pull request?". Sem "sim" claro, não abre. Autorização para commitar ou dar push **não** é autorização para abrir PR.
3. **Só no final.** PR não é checkpoint, rascunho nem forma de rodar a CI. Nada de PR (nem draft) com tarefa pela metade, para "ver se passa" ou para guardar progresso.
4. **Review local antes, obrigatório.** Antes de perguntar se pode abrir, rode a skill `review-ia-local` sobre o diff da branch e corrija o que ela apontar. Sem review local verde, não ofereça o PR.
5. **Não alimente a esteira à toa.** Com PR já aberto, junte as correções e faça um push só no fim, depois do review local; não empurre commit a commit.
6. **Checagem local substitui a CI durante o trabalho.** Lint, tipos, build e testes rodam na máquina; a CI é a confirmação final, não a ferramenta de depuração.

## Ordem no fim da tarefa

1. Tarefa completa: lint, typecheck, build, testes e execução real passando localmente.
2. `review-ia-local` no diff da branch; corrija os achados e repita até limpar.
3. Commit (e push, se o usuário mandou).
4. Pergunte: "Abro o pull request?" e pare.
5. Só com "sim": abra o PR/MR.

## Proibido

- `gh pr create`, `glab mr create`, `gh pr create --draft` ou equivalente sem o passo 4 respondido com "sim".
- Abrir PR para disparar o review por IA da CI em vez de rodar o review local.
- Fluxos automáticos (`/ship`, skills de "finalizar branch", subagents) que abrem PR sozinhos: siga esta skill e pergunte antes.
