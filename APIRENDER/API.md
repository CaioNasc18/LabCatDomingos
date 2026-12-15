# Rotas da API

Base: `https://<nome>.onrender.com` (ou `http://localhost:3000`)

Corpo e respostas em JSON. Todas as rotas, exceto `/`, `/login/` e `/recuperar-password/…`, precisam do cabeçalho
`Authorization: Bearer <token>`.

Erros: `{"erro": "mensagem"}`, com estes códigos:
- **400**: dados inválidos ou regra de negócio da BD (por exemplo, "A encomenda ainda não foi aceite.");
- **401**: sem token ou token inválido;
- **403**: sem permissão;
- **404**: não encontrado.

As permissões vêm da tabela `perfil_funcionalidade` (funcionalidades "Mobile").

| Método | Rota | Quem | Funcionalidade |
|---|---|---|---|
| GET | `/` | todos | — (estado da API e da BD) |
| POST | `/login/` | todos | — |
| DELETE | `/logout/` | com sessão | — |
| GET | `/sync/` | cliente, colaborador, administrador | — |
| POST | `/encomendas/` | cliente, administrador | Criar Encomenda |
| POST | `/trabalhos/:id/assumir` | colaborador, administrador | Assumir trabalho |
| POST | `/execucoes/:id/concluir` | quem assumiu a etapa | Executar trabalho |
| POST | `/trabalhos/:id/estado` | colaborador, administrador | Alterar situação do trabalho |
| POST | `/encomendas/:id/aceitar` | administrador | — |
| POST | `/trabalhos/:id/notas` | colaborador (Notas) ou cliente (nos seus trabalhos) | Notas |
| POST | `/notificacoes/lidas` | com sessão | — |
| POST | `/ficheiros/` | cliente (nos seus trabalhos), colaborador, administrador | — |
| GET | `/ficheiros/:id` | quem pode ver o ficheiro | — |
| POST | `/recuperar-password/` | todos | — |
| POST | `/recuperar-password/confirmar/` | todos | — |
| POST | `/alterar-password/` | com sessão (a própria conta) | — |

`:id` de um trabalho = `id_encomenda_tipo` (tabela `encomenda_tipo_trabalho`).

---

## POST /login/

```json
{ "email": "cliente1@exemplo.pt", "password": "password123" }
```

Resposta 200 (mesmo formato da Aula 9):

```json
{
  "token": "eyJhbGciOi...",
  "utilizador_id": 3,
  "nome": "Clínica Dente",
  "perfil": "cliente",
  "cliente_id": 1
}
```

`perfil` é `administrador`, `colaborador` ou `cliente`. `cliente_id` só vem preenchido para clientes.

## DELETE /logout/

Resposta 204. A partir daí, o token deixa de ser aceite.

## GET /sync/ e GET /sync/?desde=…

- **Sem `desde`** (primeira vez no telemóvel): todos os dados, com `"completo": true`.
- **Com `desde`** (o `servidor_em` do /sync/ anterior): só o que mudou, com `"completo": false`:
  - as encomendas com alguma alteração depois dessa data (criada, aceite, mudança de estado,
    etapa iniciada ou concluída, nota ou ficheiro novo), com **todos** os seus trabalhos, dentes,
    execuções, notas e ficheiros;
  - as notificações novas;
  - as secções em `seccoes_completas` (clientes, tipos de trabalho, etapas, colaboradores e as
    duas listas de trabalhos) vêm sempre completas.
- Limitação: o que for apagado no servidor não aparece num /sync/ incremental.
- A app guarda `servidor_em` em `ultima_sincronizacao` e envia-o como `desde` no /sync/ seguinte.

Devolve sempre todas as secções, mesmo vazias (`[]`).

| Secção | Cliente | Colaborador / administrador |
|---|---|---|
| `clientes` | só o seu | todos os ativos |
| `encomendas` | só as suas; estado simplificado; sem `data_aceitacao` | todas, com o estado real |
| `trabalhos` | só os seus; estado simplificado | todos (com `motivo_espera`) |
| `pacientes` | os das suas encomendas (`idade`, não a data de nascimento) | todos |
| `medicos` | os das suas encomendas | todos |
| `trabalho_dentes` | dentes (FDI) dos seus trabalhos | todos |
| `tipos_trabalho` | ativos | ativos |
| `etapas` | `[]` | etapas do processo ativo de cada tipo |
| `execucoes` | `[]` | todas (quem, quando, etapa seguinte) |
| `colaboradores` | `[]` | ativos, incluindo os administradores |
| `trabalhos_disponiveis` | `[]` | `vw_trabalhos_disponiveis` |
| `trabalhos_atribuidos` | `[]` | `vw_trabalhos_atribuidos` do próprio |
| `notas` | as visíveis ao cliente e as que escreveu | todas |
| `ficheiros` | os visíveis ao cliente e os que enviou | todos (ficheiros e fotografias) |
| `notificacoes` | as suas | as suas |
| `completo`, `seccoes_completas` | ver acima | |
| `servidor_em` | hora do servidor (UTC), para o próximo `desde` | |
| `eu` | dados do utilizador autenticado | |

Estados que o cliente vê (`fn_estado_cliente`):
- Em avaliação → **Por iniciar**
- Por iniciar, Em processamento e Em prova → **Em processamento**
- Em espera → **Em espera**
- Concluído e Entregue → **Concluído**

Exemplo de uma linha de `trabalhos`:

```json
{
  "id_encomenda_tipo": 1, "id_encomenda": 1, "codigo": "ENC-2026-0001",
  "id_tipo_trabalho": 1, "tipo_trabalho": "Coroa Zr.", "estado": "Em processamento",
  "natureza": "Físico", "cor": "A2", "material_a_enviar": null,
  "data_prevista_consulta": null, "notas": null, "id_paciente": 1,
  "data_limite": "2026-11-28 11:02:38.703162"
}
```

## POST /encomendas/

```json
{
  "paciente": { "nome": "João Silva", "idade": 40, "sexo": "M" },
  "cedula_medico": "C-1234",
  "observacoes": "Nota extra da clínica",
  "trabalhos": [
    { "id_tipo_trabalho": 1, "natureza": "Físico", "cor": "A2",
      "material_a_enviar": "Moldagem", "data_prevista_consulta": "2026-12-01",
      "notas": "", "dentes": [11, 21] }
  ]
}
```

- O cliente cria sempre para si. O administrador tem de indicar também `"id_cliente": <n>`.
- Em vez de `idade`, pode enviar-se `data_nascimento` (`"1986-05-02"`).
- `natureza` é `"Físico"` ou `"Digital"`.

Resposta 201:

```json
{ "id_encomenda": 2, "codigo": "ENC-2026-0002", "trabalhos": [3] }
```

A encomenda fica "Em avaliação" e os administradores recebem uma notificação (trigger).

## POST /trabalhos/:id/assumir

```json
{ "id_etapa": 1 }
```

Resposta 201: `{ "id_execucao": 1 }`. Chama `sp_assumir_etapa`. A BD recusa quando:
- a encomenda ainda não foi aceite;
- o trabalho está em espera;
- é Faturação ou envio final antes de o trabalho estar concluído;
- a etapa é de outro processo;
- a etapa já está em curso.

## POST /execucoes/:id/concluir

Encaminhar para um colega (ou para o administrador):

```json
{ "id_colaborador_seguinte": 1, "id_etapa_seguinte": 2, "observacoes": "Segue para impressão" }
```

Deixar o trabalho disponível: enviar `{}` ou só `observacoes`.

Chama `sp_concluir_etapa`. Só quem assumiu a etapa a pode concluir. Concluir
"Embalamento e envio final" entrega o trabalho, se as etapas obrigatórias estiverem feitas.

## POST /trabalhos/:id/estado

```json
{ "estado": "Em espera", "justificacao": "Falta o modelo" }
```

O `estado` pode ser:
- `"Em espera"` (a justificação é obrigatória);
- `"Em processamento"` (retomar);
- `"Concluído"` (a qualquer momento).

Chama `sp_alterar_estado_trabalho`. O histórico e a notificação ao cliente são feitos pelos triggers.

## POST /trabalhos/:id/notas

```json
{ "conteudo": "Modelo com bolha", "visibilidade": "interna" }
```

- **Colaborador:** `visibilidade` é `"interna"` (por omissão) ou `"cliente"`.
- **Cliente:** só nos seus trabalhos, e a nota fica sempre visível para ele. Os administradores são notificados.

## POST /notificacoes/lidas

- `{}` marca todas as notificações como lidas.
- `{ "ids": [4, 5] }` marca só essas.

Resposta: `{ "marcadas": 2 }`

## POST /ficheiros/ (Aula 11)

Pedido `multipart/form-data` (não JSON), com estes campos:

| Campo | Valor |
|---|---|
| `ficheiro` | o ficheiro (até 15 MB) |
| `trabalho_id` | `id_encomenda_tipo` do trabalho |
| `nome` | nome do ficheiro (ex.: `scan.stl`) |
| `tipo` | `stl`, `imagem`, `pdf` ou `outro` |
| `visibilidade` | `interna` ou `cliente` (o cliente envia sempre `cliente`) |

Resposta 201:

```json
{ "id": 3, "trabalho_id": 1, "nome": "prova.png", "tipo": "imagem", "visibilidade": "interna",
  "tamanho": 20431, "criado_em": "2026-11-30 09:42:05", "url": "https://<api>/ficheiros/3" }
```

Erros: 400 (campo em falta ou inválido), 404 (trabalho que não é do cliente), 413 (mais de 15 MB).

## GET /ficheiros/:id

Devolve o conteúdo do ficheiro (bytes), com `Content-Type` e `Content-Disposition`.
Precisa do cabeçalho `Authorization`, como as outras rotas. O cliente só consegue
descarregar os ficheiros visíveis para ele e os que ele próprio enviou.

No `/sync/`, cada linha de `ficheiros` traz `nome` e `url` (o endereço desta rota),
como pede a Aula 11.

---

## Login de uma conta por aprovar

Contas pedidas na webpage ("Pedir credenciais") ficam pendentes até o laboratório as aprovar.
Com a password certa, `POST /login/` responde **403** `{"erro": "A sua conta ainda aguarda aprovação do laboratório."}`.
Com a password errada continua a ser 401 (não se revela que a conta existe).

## POST /recuperar-password/

Pede um código de recuperação. Envia um e-mail com um **código de 6 dígitos** (para a app) e um link
(para o site). Válidos durante 1 hora, uma única vez. No máximo 3 pedidos por hora.

```json
{ "email": "cliente1@exemplo.pt" }
```

Resposta 200, sempre igual (exista ou não a conta, para não revelar quem tem conta):

```json
{ "mensagem": "Se existir uma conta ativa com esse email, enviámos um código de 6 dígitos. É válido durante 1 hora." }
```

## POST /recuperar-password/confirmar/

```json
{ "email": "cliente1@exemplo.pt", "codigo": "482913", "password": "novaPass123" }
```

- **200** `{"mensagem": "Password alterada. Já pode entrar com a nova password."}`
- **400** código errado (`"Código errado. Restam 4 tentativas."`), expirado ou password fraca
  (mínimo 8 caracteres, com letras e números)
- **429** `{"erro": "Demasiadas tentativas. Peça um novo código."}` (5 tentativas erradas)

A password é gravada no formato do Django, por isso serve também para o backoffice.

Fluxo sugerido na app: ecrã "Esqueceu a password?" → pedir o email → `POST /recuperar-password/` →
ecrã com o código e a nova password → `POST /recuperar-password/confirmar/` → voltar ao login.

## POST /alterar-password/

Com sessão iniciada (cabeçalho `Authorization`). Altera a password da própria conta.

```json
{ "password_atual": "password123", "password_nova": "novaPass123" }
```

- **200** `{"mensagem": "Password alterada."}`
- **400** password atual errada, nova igual à atual ou fraca (mínimo 8 caracteres, com letras e números)

A nova password é gravada no formato do Django (serve também para o backoffice).

## POST /encomendas/:id/aceitar

Só o administrador. Aceita um pedido "Em avaliação" (procedimento `sp_aceitar_encomenda`):
a encomenda e os trabalhos passam a "Por iniciar" e ficam disponíveis para os colaboradores.

```json
{ "data_limite": "2026-12-31" }
```

- **200** `{"ok": true, "id_encomenda": 7, "data_limite": "2026-12-31"}`
- **400** data em falta ou não futura, ou encomenda que não está "Em avaliação"
- **403** quem não é administrador

O administrador também cria encomendas com `POST /encomendas/`, indicando o `id_cliente` da clínica.
