# Política de publicação e reviews em Pull Requests

Documento proprietário desta política. As regras em
`ai/shared/AGENTS.md` referenciam este arquivo; adapters (`.cursor`,
`.claude`) não devem duplicar o texto.

Aplica-se a PRs sob nossa responsabilidade, com qualquer agente ou
ferramenta, atual ou futura, e também ao fluxo Git manual. Cobre a
publicação do PR (seção 6, *Gate de publicação*) e o tratamento do
feedback depois dela (seções 1 a 5).

## 1. Distinções obrigatórias

| Conceito | O que é | Como consultar (exemplos) |
|---|---|---|
| Comentário geral | Comentário no PR, fora de linha | `gh api repos/.../issues/<n>/comments` |
| Review submetido | Veredito (`APPROVED`, `CHANGES_REQUESTED`, `COMMENTED`) | `gh pr view --json reviews,reviewDecision` |
| Comentário inline | Comentário ligado a um trecho | parte do review ou da thread |
| Review thread | Conversa agrupada (pode estar aberta ou resolvida) | GraphQL `pullRequest.reviewThreads` |

Lista vazia de comentários gerais **não** prova ausência de threads
inline. `MERGEABLE` não é aprovação técnica. CI ausente não é CI verde.
Thread resolvida não cancela sozinha um `CHANGES_REQUESTED`. Push
bem-sucedido não encerra o PR.

## 2. Ciclo obrigatório

**Consultar → Classificar → Corrigir → Validar → Publicar → Responder →
Resolver → Reconsultar.**

### Consultar

Antes de declarar a tarefa pronta ou o PR como `READY`:

1. Confirmar repositório (`-R`), número do PR, HEAD e branch base.
2. Buscar comentários gerais.
3. Buscar reviews submetidos e `reviewDecision`.
4. Buscar comentários inline e **todas** as review threads
   (resolvidas e não resolvidas).
5. Verificar comentários novos após o último push.

### Classificar

Cada apontamento recebe uma decisão:

- **Procedente** — corrigir.
- **Não procedente** — justificar na thread.
- **Dúvida respondida** — esclarecer sem mudança de código, se bastar.
- **Fora do escopo** — encaminhar ou registrar follow-up.
- **Bloqueado** — dependência externa ou falta de permissão; manter
  aberto e informar.

### Corrigir e validar

Para procedentes: causa, menor correção adequada, testes quando
necessário, validações relevantes, sem refatoração oportunista.

### Publicar

Commit e push só após validação. Confirmar que o commit está no HEAD
do PR (`gh pr view --json headRefOid` / comparação com o SHA local).

### Responder

Responder **na thread correspondente**, com:

- o que foi identificado;
- o que foi corrigido ou por que não será alterado;
- SHA do commit, quando houver correção;
- validação executada.

Proibido responder só com "fixed", "done" ou equivalentes sem contexto.
Não mencionar ferramentas de IA na resposta pública.

### Resolver

Após responder, e se o fluxo do repositório permitir:

- resolver a thread quando o apontamento estiver atendido;
- não resolver sem análise;
- não resolver com problema técnico ainda aberto;
- não resolver unilateralmente o que exige concordância explícita do
  revisor;
- se faltar permissão ou aceite, manter aberta e informar o motivo.

Métodos oficiais preferidos: `gh api graphql` com
`resolveReviewThread`, ou a UI do GitHub. Se a operação falhar,
registrar a limitação e **não** declarar a thread tratada.

### Reconsultar

Depois de escrever no GitHub:

1. Buscar de novo as threads.
2. Confirmar que a resposta aparece.
3. Confirmar que a resolução persistiu (`isResolved`).
4. Identificar comentários novos.
5. Conferir `reviewDecision` atual.

Não declarar sucesso só pelo retorno do comando de escrita.

## 3. Status de conclusão do PR

| Status | Quando usar |
|---|---|
| `READY` | Código publicado; testes ok; CI obrigatório verde (se existir); feedback tratado; respostas publicadas; threads resolvidas quando apropriado; restantes justificadas; reviews obrigatórios satisfeitos; HEAD e base confirmados; sem finding bloqueante |
| `AWAITING_REVIEW` | Trabalho do nosso lado concluído (código, validações e feedback já tratado); falta apenas revisão humana, aprovação obrigatória ou re-review |
| `BLOCKED` | Pendência acionável ainda nossa: comentário sem tratamento, resposta não publicada, thread bloqueante aberta, CI obrigatório falhando, ou `CHANGES_REQUESTED` / finding técnico ainda não atendido |

Não use `BLOCKED` só porque a aprovação obrigatória ainda não chegou —
nesse caso o status é `AWAITING_REVIEW`. Um PR **não** fica `READY`
apenas porque o código foi enviado.

## 4. Worktrees

Code review e tratamento de threads reutilizam o checkout da tarefa.
Não criar worktree só para responder comentários. Política completa:
`ai/shared/docs/worktrees-and-storage.md`.

## 5. Autorizações

Merge, auto-merge, force push e bypass de proteção continuam exigindo
autorização explícita (`AGENTS.md`, "Ações que exigem autorização
explícita").

## 6. Gate de publicação

Vale antes de **abrir** e antes de **atualizar** um PR (push novo,
edição de título ou de descrição). Qualquer item não atendido bloqueia
a publicação até ser corrigido. Item que não se aplica é dito, com o
motivo; nunca é dado como atendido em silêncio.

### Antes de publicar

| Item | O que conferir |
|---|---|
| Card | O PR pertence ao card efetivamente desenvolvido, não a um card vizinho, pai ou de outra equipe |
| Rastreador | Responsável e status do card coerentes com o trabalho; reatribuição automática desfeita quando não for do desenvolvedor |
| Branch | Nome da branch e identificador da tarefa batem com o card |
| Título | Segue a convenção real do projeto. Na mesma entrega em vários repositórios, os títulos são funcionalmente idênticos |
| Corpo | Descreve o que cada módulo muda. As particularidades vão no corpo, não no título |
| Template | O template oficial do repositório está preenchido por inteiro, sem placeholder e respeitando as regras de cada campo. Quando o template ou a convenção pede um único tipo de mudança, só uma opção fica marcada |
| Campo de vínculo | O campo do template que pede o link do card ou ticket aponta para o próprio card tratado pelo PR, mesmo quando o rótulo fala em aprovação. Não procurar outro card para preenchê-lo nem declarar aprovação pendente sem fonte |
| Base | Branch de destino confirmada pela regra do repositório, não pela do repositório anterior |
| Escopo | O diff real (`gh pr diff --name-only` ou `git diff --stat <base>...HEAD`) contém só o escopo da tarefa |
| Afirmações | Dependências, aprovações e impedimentos citados existem e são verificáveis (PR, contrato, card, review) |
| Aprovações | Aprovação existente é diferente de aprovação no HEAD atual. Citar o commit de cada aprovação e não apresentar como aprovado um HEAD que não recebeu aprovação |
| Precisão | Fato, hipótese, inferência e decisão aparecem separados (`AGENTS.md`, *Fato, hipótese, inferência, decisão*). Dedução não é escrita como fato comprovado |
| Commits | Seguem a governança do hub: convenção do projeto, sem trailer de coautoria, sem menção a ferramenta, identidade e assinatura preservadas |
| Evidências | Só testes e validações executados, com o comando ou o resultado. O que não foi validado é dito como não validado |
| Presunção | Nenhum card, vínculo, aprovação, impedimento ou referência inferido por aproximação |

### Depois de publicar

1. Reconsultar o PR no GitHub (`gh pr view <n> -R owner/repository
   --json title,body,baseRefName,headRefName,headRefOid,files`). O
   retorno do comando de escrita não basta.
2. Conferir no que ficou publicado: título, descrição, links, base,
   HEAD e escopo.
3. Confirmar a rastreabilidade com o rastreador: o card citado no PR é
   o card que referencia o PR.
4. Corrigir qualquer divergência e reconsultar antes de reportar
   sucesso.

Essa conferência é do agente ou de quem publica. Não depende da
revisão do desenvolvedor para pegar erro básico.

### O que o gate não substitui

Passar no gate não substitui build, lint, testes, CI, a auditoria
pré-PR, code review nem a autorização de merge (seção 5).

## Referências

- Regras resumidas: `ai/shared/AGENTS.md` (Pull Requests; estado da
  execução)
- Evidências: `ai/shared/knowledge/engineering-learnings.md`
