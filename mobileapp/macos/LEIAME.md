# LAB Catarina Domingos — app ligada à nossa API (Node + Render + Neon)

Versão completa (com logo e paleta) + login real, sessão, /sync/ e base de dados local,
ligada à **nossa API** (Node + Express, pasta `api_lab`).

## Instalar

1. Criar (ou usar) um projeto Flutter chamado `lab_catarina_domingos`, numa pasta **sem acentos** (ex.: `C:\dev\lab_catarina_domingos`).
2. Substituir as pastas `lib/` e `assets/` e o ficheiro `pubspec.yaml` pelos deste zip.
3. Em `android/app/src/main/AndroidManifest.xml`:
   - antes de `<application`, acrescentar:
     ```xml
     <uses-permission android:name="android.permission.INTERNET"/>
     ```
   - dentro da tag `<application ...>`, acrescentar o atributo:
     ```xml
     android:usesCleartextTraffic="true"
     ```
     (só é preciso para testar com a API no computador, `urlLocal`, que usa `http`;
     o Render usa `https`)
4. `flutter clean` e `flutter pub get`.
   Se o `pub get` se queixar das versões, apagar as 5 linhas dos pacotes no pubspec e correr:
   `flutter pub add go_router http sqflite path crypto`
5. Desinstalar a app antiga do telemóvel/emulador antes de correr (a base de dados local mudou).

## Mudar de API

Em `lib/servicos/servidor.dart`:
- preencher `urlRender` com o endereço do serviço da API no Render;
- `const String urlApi = urlRender;` (ou `urlLocal` para testar com `npm start` no computador e o emulador Android).

Utilizadores de teste (criados com `npm run dados-teste` na API, password `password123`):
`cliente1@exemplo.pt`, `colaborador1@laboratorio.pt`, `admin1@laboratorio.pt`.

## Divisão pelo grupo (cabeçalho "PESSOA N" em cada ficheiro)

| Pessoa | Parte | Ficheiros (`lib/`) |
|---|---|---|
| 1 — Neru | Base, sessão e dados | `main.dart`, `tema.dart`, `modelos/`, `servicos/basededados.dart`, `dados_locais.dart`, `servidor.dart`, `ficheiro.dart`, `widgets/widgets_comuns.dart` (só o Neru o altera), `ecras/comum/`: `pagina_inicial`, `pagina_login`, `conta`, `ficheiros`, `ecra_cliente`, `ecra_colaborador` |
| 2 — Caio | Cliente: consulta, notificações e segurança da conta | `ecras/cliente_consulta/` (início, encomendas, detalhe, notas), `ecras/comum/notificacoes.dart`, `definicoes_notificacoes.dart`, `servicos/preferencias_notificacoes.dart`, `ecras/comum/recuperar_password.dart`, `alterar_password.dart`, `campo_password.dart` |
| 3 — Barbara | Cliente: nova encomenda | `ecras/cliente_nova/` (passos 1–4, odontograma, rascunho, ficheiros, câmara no passo 3) |
| 4 — Flavio | Colaborador: trabalhos e administrador | `ecras/colaborador_trabalhos/` (início, disponíveis, meus trabalhos, detalhe, assumir), `ecras/administrador/` (pedidos por aceitar, aceitar pedido) |
| 5 — Robin | Colaborador: execução | `ecras/colaborador_execucao/` (executar, finalizar, encaminhar, espera, concluir, notas, ficheiros, câmara, histórico das etapas, ver odontograma) |

A API (`API_LabCatDomingos`, Node + Express no Render) é partilhada; o lado da app que fala com ela é o
`servicos/servidor.dart` (Pessoa 1 (Neru)).

## Como os dados chegam aos ecrãs (Aulas 9 e 10)

1. **Arranque com sessão / login:** primeiro mostram-se os dados guardados no telemóvel e
   a seguir faz-se o `/sync/`.
2. **/sync/ incremental:** o primeiro de cada utilizador é completo; os seguintes enviam
   `desde = ultima_sincronizacao` e só trazem o que mudou (as linhas recebidas substituem as
   antigas com a mesma chave).
3. **De tempos a tempos:** puxar uma lista para baixo (pull-to-refresh) faz um novo `/sync/`.
   Se já houver um a decorrer, não se pede outro.
4. **Envio de dados (padrão outbox):** cada ação (criar encomenda, assumir, nota,
   finalizar/encaminhar, espera, retomar, concluir, notificação lida) grava-se primeiro nas
   tabelas locais e na tabela `envios_pendentes` com `pendente_envio = 1`, e tenta-se enviar.
   - aceite pela API: `pendente_envio = 0`;
   - sem rede: fica pendente (aviso no ecrã) e é enviada antes do próximo `/sync/`;
   - recusada pela API (ex.: encomenda ainda não aceite): aparece a mensagem e o próximo
     `/sync/` é completo, para desfazer a alteração local.
5. A base de dados local passou à versão 2: a tabela `envios_pendentes` é criada no
   `onCreate` (instalação nova) e no `onUpgrade` (quem já tinha a app).

## Ficheiros (Aula 11)

- `servicos/ficheiro.dart`: classe **Ficheiro** com `guardar`, `ler`, `descarregarDoTrabalho` e `enviar`
  (multipart), usando o `path_provider`. O nome local usa sempre o id do registo (`<id>_<nome>`).
- Tocar num ficheiro descarrega-o da API (com o token) e guarda-o na pasta persistente; as imagens
  abrem na app, os outros tipos ficam guardados no telemóvel.
- Enviar ficheiro: cliente no passo 3 da nova encomenda; colaborador em Executar trabalho ›
  Consultar ficheiros › Adicionar ficheiro (e a partir da Nova nota). O envio passa pelo outbox:
  sem rede fica guardado e segue depois.
- **Não dado nas aulas:** escolher um ficheiro do telemóvel usa o pacote `file_picker`.
- Novos pacotes no `pubspec.yaml`: `path_provider` e `file_picker`. Correr `flutter pub get`.
- A base de dados local passou à versão 3 (`onUpgrade` acrescenta uma coluna a `envios_pendentes`).

## Câmara (Aula 12)

- Pacote `image_picker` (`ImagePicker().pickImage(source: ImageSource.camera / gallery, imageQuality: 85)`).
- Ecrã `ecras/colaborador_execucao/ecra_camera.dart` (rota `/colaborador/camera`), aberto em
  Executar trabalho › "Fotografar trabalho" (o trabalho já vem escolhido).
  Escolhe-se o trabalho, tira-se a foto (ou galeria), escolhe-se a visibilidade e Guardar.
- A foto é guardada na pasta persistente e registada na tabela `fotos_pendentes`; o ecrã
  **nunca** fala com o servidor. Em cada sincronização (`Basededados().sincronizar()`)
  `enviarFotosPendentes()` envia a fila para `POST /ficheiros/` e apaga as linhas enviadas;
  sem rede ficam na fila ("Por enviar").
- A base de dados local passou à versão 4 (`onUpgrade` cria `fotos_pendentes`).
- **Permissões (obrigatório):**
  - Android — `android/app/src/main/AndroidManifest.xml`, antes de `<application>`:
    `<uses-permission android:name="android.permission.CAMERA"/>`
  - iOS — `ios/Runner/Info.plist`:
    `<key>NSCameraUsageDescription</key><string>Fotografar os trabalhos</string>` e
    `<key>NSPhotoLibraryUsageDescription</key><string>Escolher fotos da galeria</string>`
- Correr `flutter pub get` depois de copiar o `pubspec.yaml`.
- No emulador Android a câmara é simulada (cena virtual); funciona para testar.


## Conta: recuperar e alterar a palavra-passe

- Login › **Esqueceu a senha?** abre `ecras/comum/recuperar_password.dart` (Recuperar conta):
  1. e-mail → `POST /recuperar-password/` (a API envia um código de 6 dígitos por e-mail);
  2. código + nova palavra-passe (2 vezes) → `POST /recuperar-password/confirmar/` → volta ao login.
- Conta do cliente / Perfil do colaborador › **Alterar palavra-passe** abre
  `ecras/comum/alterar_password.dart` (atual + nova 2 vezes) → `POST /alterar-password/`.
- Regras (iguais às da API): mínimo 8 caracteres, com letras e números.
- Precisam de rede (não passam pelo outbox: só a API pode confirmar o código ou a password atual).
- Depois de alterar/recuperar, o hash guardado no telemóvel é atualizado, por isso o login sem rede
  passa a aceitar a nova palavra-passe. Se a password for mudada noutro sítio (site, backoffice),
  o login com a nova confirma-a na API e atualiza o telemóvel.
- Conta pedida no site e ainda por aprovar: o login mostra "A sua conta ainda aguarda aprovação do laboratório."

## Câmara do cliente

- Nova encomenda › passo 3: botões **Câmara** e **Galeria** (além de "Adicionar ficheiros").
  A foto fica na lista com miniatura e é enviada com os outros ficheiros quando a encomenda é criada
  (outbox: sem rede, segue depois). As fotos do cliente ficam sempre visíveis para o cliente.
- `Ficheiro().fotografar(ImageSource)` em `servicos/ficheiro.dart`.

## Novidades (feedback do grupo)

- **Administrador na app:** entra no mesmo ecrã do colaborador (tudo igual) e no Início tem ainda
  **Pedidos por aceitar** (encomendas "Em avaliação" → escolher a data limite no calendário → aceitar,
  `POST /encomendas/:id/aceitar`) e **Nova encomenda** para uma clínica (no passo 1, campo "Clínica" que abre uma lista com pesquisa — sem dropdown).
- **Notas do cliente:** no detalhe da encomenda › Notas, o cliente escreve uma nota ao laboratório
  quando quiser (escolhe o trabalho, se houver mais do que um). As notas da clínica aparecem com o nome
  da clínica, para o cliente e para o laboratório. Passa pelo outbox, por isso funciona sem rede.
- **Calendário na data da consulta:** ícone do calendário no campo (showDatePicker em português, com o
  pacote `flutter_localizations` do próprio Flutter). Continua a dar para escrever a data à mão.
- **Odontograma com dentes desenhados:** cada dente tem a forma do seu tipo (incisivo, canino,
  pré-molar, molar) e o número FDI; selecionado fica dourado.
- **Adicionar trabalho:** botão dourado em destaque, que diz o que vai adicionar
  ("Adicionar Coroa · 2 dentes") e explica o que falta quando ainda não dá.
- **Muitos dentes:** os ecrãs mostram um resumo (`resumoDentes` em `modelos/trabalho.dart`):
  arcada completa → "Arcada superior/inferior" ou "Ambas as arcadas"; dentes seguidos → intervalo
  ("11–14"); o resto separado por vírgulas. Se mesmo assim for longo, o texto passa para a linha
  seguinte (sem "overflowed"). À API continuam a ir os dentes um a um.
- **Notificações:** o sino de cima saiu; o ícone Notificações da barra de baixo mostra o número de
  não lidas (badge). Perfil › Notificações (`ecras/comum/definicoes_notificacoes.dart`): ligar/desligar
  cada tipo (cliente: estado dos trabalhos, notas; colaborador: encaminhamentos, notas; administrador:
  também novos pedidos), mostrar o número, esconder lidas com mais de 30 dias, marcar todas como lidas.
  Fica guardado no telemóvel (`servicos/preferencias_notificacoes.dart`); a app não tem push, por isso
  estas definições só mudam a lista e o número.
- **Alterações por enviar:** quando se faz algo sem rede (nota, assumir/concluir, foto…), aparece por
  baixo da barra de cima "N alterações por enviar" com o botão **Enviar agora**; desaparece quando tudo
  chega ao servidor. Conta o outbox (`envios_pendentes`) e as `fotos_pendentes` (`porEnviar` em
  `servicos/basededados.dart`, widget `AvisoPorEnviar`).
- **Colaborador › Histórico das etapas** (`colaborador_execucao/historico_etapas.dart`): etapa em curso
  e concluídas (mais recente primeiro) com colaborador, início, fim, duração e observações. Abre-se no
  Detalhe do trabalho e em Executar trabalho.
- **Colaborador › Ver odontograma** (`colaborador_execucao/ver_odontograma.dart`): os dentes do trabalho
  a dourado, só para consulta (o `Odontograma` tem agora `soLeitura`).
- **Português de Portugal:** "palavra-passe" em vez de "senha" (login, recuperação, mensagens da API);
  calendário em `pt_PT`.
- **Tema claro/escuro:** ícone do sol/lua no canto superior direito (cliente e colaborador), onde antes estava a câmara. A escolha fica guardada no telemóvel.
