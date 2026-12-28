import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'dados_locais.dart';
import 'ficheiro.dart';
import 'servidor.dart';

// Alterações feitas sem rede que ainda não chegaram ao servidor
// (outbox + fotos). O aviso "N alterações por enviar" ouve este valor.
final porEnviar = ValueNotifier<int>(0);

/*
PESSOA 1 (Neru) — Base de dados local.

Duas partes:
1. Tabela utilizadores: credenciais (salt:hash), token, perfil e sessão.
   É exclusiva da app, não vem do /sync/.
2. Uma tabela por secção do JSON do /sync/ (trabalhos, pacientes, ...).
   As colunas são criadas a partir dos campos que a API devolve, para que
   cada tabela tenha "a mesma forma" da secção.
3. Tabela envios_pendentes (padrão outbox): cada alteração feita na app
   grava-se primeiro no telemóvel com pendente_envio = 1 e só passa a 0
   quando a API a aceita. Sem rede, fica para o próximo /sync/.

Sincronização: o primeiro /sync/ de cada utilizador é completo; os
seguintes enviam desde = ultima_sincronizacao e só trazem o que mudou.
*/

// Secções do JSON do /sync/ da nossa API (ver API.md da api_lab)
const List<String> seccoesSync = [
  'clientes',
  'encomendas',
  'trabalhos',
  'pacientes',
  'medicos',
  'trabalho_dentes',
  'tipos_trabalho',
  'etapas',
  'execucoes',
  'colaboradores',
  'trabalhos_disponiveis',
  'trabalhos_atribuidos',
  'notas',
  'ficheiros',
  'notificacoes',
];

// Nome da tabela local de cada secção
String tabelaDaSeccao(String seccao) => seccao;

// Num /sync/ incremental, as linhas recebidas substituem as que têm a
// mesma chave (equivalente ao INSERT OR REPLACE).
const Map<String, String> chavesSync = {
  'encomendas': 'id_encomenda',
  'trabalhos': 'id_encomenda_tipo',
  'pacientes': 'id_paciente',
  'medicos': 'id_medico',
  'notificacoes': 'id_notificacao',
};

// Secções que pertencem a um trabalho: o /sync/ envia-as todas para cada
// trabalho que mudou, por isso as antigas desse trabalho são substituídas.
const List<String> seccoesDoTrabalho = [
  'trabalho_dentes',
  'execucoes',
  'notas',
  'ficheiros',
];

class Basededados {
  static Database? _bd;
  // Sincronização em curso (para não sobrepor pedidos)
  static Future<String?>? _sincronizacaoEmCurso;

  Future<Database> get database async {
    _bd ??= await _abrir();
    return _bd!;
  }

  Future<Database> _abrir() async {
    final caminho = join(await getDatabasesPath(), 'laboratorio.db');
    return openDatabase(
      caminho,
      version: 4,
      // Instalação nova: cria todas as tabelas
      onCreate: (db, versao) async {
        await _criarTabelaUtilizadores(db);
        await _criarTabelaRespostas(db);
        await _criarTabelaEnvios(db);
        await _criarTabelaFotosPendentes(db);
      },
      // Quem já tinha a app instalada: só acrescenta o que falta
      onUpgrade: (db, versaoAntiga, versaoNova) async {
        if (versaoAntiga < 2) {
          await _criarTabelaEnvios(db);
        } else if (versaoAntiga < 3) {
          // Versão 3: trabalhos temporários (ficheiros de encomendas offline)
          await db.execute(
            'ALTER TABLE envios_pendentes ADD COLUMN trabalhos_temporarios TEXT',
          );
        }
        if (versaoAntiga < 4) {
          // Versão 4 (Aula 12): fila das fotografias tiradas com a câmara
          await _criarTabelaFotosPendentes(db);
        }
      },
    );
  }

  // Alterações feitas na app à espera de serem enviadas à API (outbox)
  Future<void> _criarTabelaEnvios(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS envios_pendentes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        login TEXT NOT NULL,
        rota TEXT NOT NULL,
        corpo TEXT NOT NULL,
        descricao TEXT,
        temporarios TEXT,
        execucao_temporaria INTEGER,
        trabalhos_temporarios TEXT,
        criado_em TEXT,
        resposta TEXT,
        erro TEXT,
        pendente_envio INTEGER NOT NULL DEFAULT 1
      )
    ''');
  }

  Future<void> _criarTabelaUtilizadores(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS utilizadores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        login TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        token TEXT,
        nome TEXT,
        perfil TEXT,
        cliente_id INTEGER,
        ultima_sincronizacao TEXT,
        sessao_ativa INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  // Guarda o último JSON recebido (para o ecrã de teste o mostrar)
  Future<void> _criarTabelaRespostas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS respostas_api (
        rota TEXT PRIMARY KEY,
        corpo TEXT
      )
    ''');
  }

  // ---------------- Hash da password ----------------

  String _gerarSalt() {
    final aleatorio = Random.secure();
    final valores = List<int>.generate(16, (_) => aleatorio.nextInt(256));
    return base64Url.encode(valores);
  }

  String _calcularHash(String password, [String? salt]) {
    final s = salt ?? _gerarSalt();
    final hash = sha256.convert(utf8.encode(s + password)).toString();
    return '$s:$hash';
  }

  bool _verificarPassword(String password, String guardado) {
    final partes = guardado.split(':');
    if (partes.length != 2) return false;
    return _calcularHash(password, partes[0]) == guardado;
  }

  // ---------------- Utilizadores e sessão ----------------

  // 1.º caminho: utilizador já conhecido -> valida pelo hash, sem rede.
  // 2.º caminho: utilizador novo -> contacta a API /login/.
  // Sem rede no 2.º caminho, a exceção chega ao ecrã de login.
  Future<bool> validarUtilizador(String login, String password) async {
    final bd = await database;
    final resultado = await bd.rawQuery(
      'SELECT password_hash FROM utilizadores WHERE login = ?',
      [login],
    );
    if (resultado.isNotEmpty) {
      final hash = resultado.first['password_hash'] as String;
      if (_verificarPassword(password, hash)) {
        await _definirSessaoAtiva(login);
        return true;
      }
      // Password diferente da guardada: pode ter sido alterada noutro sítio
      // (recuperação por e-mail, backoffice). Confirma-se na API, se houver rede.
      try {
        final dadosLogin = await const Servidor(
          url: urlApi,
        ).login(login, password);
        if (dadosLogin == null) return false;
        await adicionarUtilizador(login, password, dadosLogin);
        await _definirSessaoAtiva(login);
        return true;
      } catch (e) {
        return false;
      }
    }

    const servidor = Servidor(url: urlApi);
    final dadosLogin = await servidor.login(login, password);
    if (dadosLogin == null) {
      return false;
    }
    await adicionarUtilizador(login, password, dadosLogin);
    await _definirSessaoAtiva(login);
    return true;
  }

  Future<void> adicionarUtilizador(
    String login,
    String password,
    Map<String, dynamic> dadosLogin,
  ) async {
    final bd = await database;
    await bd.insert('utilizadores', {
      'login': login,
      'password_hash': _calcularHash(password),
      'token': dadosLogin['token'],
      'nome': dadosLogin['nome'],
      'perfil': dadosLogin['perfil'],
      'cliente_id': dadosLogin['cliente_id'],
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await guardarResposta('/login/', jsonEncode(dadosLogin));
  }

  // Depois de alterar ou recuperar a password: o login sem rede passa a
  // aceitar a nova (se o utilizador já estiver guardado no telemóvel).
  Future<void> atualizarPasswordLocal(String login, String password) async {
    final bd = await database;
    await bd.rawUpdate(
      'UPDATE utilizadores SET password_hash = ? WHERE login = ?',
      [_calcularHash(password), login],
    );
  }

  Future<void> _definirSessaoAtiva(String login) async {
    final bd = await database;
    await bd.rawUpdate('UPDATE utilizadores SET sessao_ativa = 0');
    await bd.rawUpdate(
      'UPDATE utilizadores SET sessao_ativa = 1 WHERE login = ?',
      [login],
    );
  }

  Future<Map<String, Object?>?> obterUtilizadorAtivo() async {
    final bd = await database;
    final resultado = await bd.rawQuery(
      'SELECT * FROM utilizadores WHERE sessao_ativa = 1',
    );
    if (resultado.isEmpty) return null;
    return resultado.first;
  }

  // Logout: volta a pôr sessao_ativa a 0. O utilizador fica
  // guardado, para o próximo login poder ser feito sem rede.
  Future<void> terminarSessao() async {
    DadosLocais.limpar();
    final bd = await database;
    await bd.rawUpdate('UPDATE utilizadores SET sessao_ativa = 0');
  }

  // Pede um token novo à API (se o guardado deixar de ser aceite)
  Future<bool> renovarToken(String login, String password) async {
    final dadosLogin = await const Servidor(url: urlApi).login(login, password);
    if (dadosLogin == null) return false;
    final bd = await database;
    await bd.rawUpdate('UPDATE utilizadores SET token = ? WHERE login = ?', [
      dadosLogin['token'],
      login,
    ]);
    await guardarResposta('/login/', jsonEncode(dadosLogin));
    return true;
  }

  // ---------------- Sincronização ----------------

  // 1. Envia as alterações pendentes (outbox).
  // 2. Pede o /sync/ (com desde, se já houve um /sync/ deste utilizador).
  // 3. Guarda as secções nas tabelas locais.
  // 4. Recarrega os dados em memória (mesmo sem rede, com o que há).
  // Devolve null se correu bem, ou o texto do erro.
  // Se já houver uma sincronização em curso, espera por ela (não sobrepõe).
  Future<String?> sincronizar() {
    final emCurso = _sincronizacaoEmCurso;
    if (emCurso != null) return emCurso;
    final nova = _sincronizarTudo();
    _sincronizacaoEmCurso = nova;
    return nova.whenComplete(() {
      _sincronizacaoEmCurso = null;
    });
  }

  Future<String?> _sincronizarTudo() async {
    final erro = await _sincronizarApi();
    await DadosLocais.carregar();
    await atualizarPorEnviar();
    return erro;
  }

  Future<String?> _sincronizarApi() async {
    await enviarPendentes();
    await enviarFotosPendentes();

    final ativo = await obterUtilizadorAtivo();
    if (ativo == null) return 'Não há sessão ativa.';
    final token = ativo['token'] as String?;
    if (token == null) return 'O utilizador não tem token.';

    // desde = última sincronização, mas só se as tabelas locais forem
    // deste utilizador (noutro caso pede-se tudo outra vez)
    String? desde = ativo['ultima_sincronizacao'] as String?;
    if (!await _tabelasSaoDe('${ativo['login']}')) desde = null;

    final String? corpo;
    try {
      corpo = await const Servidor(url: urlApi).sync(token, desde: desde);
    } catch (e) {
      // Guarda o erro técnico (não é mostrado ao utilizador)
      Servidor.ultimaResposta = e.toString();
      return 'Sem ligação. A mostrar os dados guardados no telemóvel.';
    }
    if (corpo == null) {
      return 'Não foi possível atualizar os dados.';
    }

    final json = jsonDecode(corpo) as Map<String, dynamic>;
    await guardarResposta('/sync/', corpo);
    await guardarDadosSync(json);

    final bd = await database;
    await bd.rawUpdate(
      'UPDATE utilizadores SET ultima_sincronizacao = ? WHERE login = ?',
      [json['servidor_em']?.toString(), ativo['login']],
    );
    return null;
  }

  // As tabelas locais são deste utilizador? (secção "eu" do último /sync/)
  Future<bool> _tabelasSaoDe(String login) async {
    final corpo = await obterResposta('/sync/');
    if (corpo == null) return false;
    try {
      final eu = (jsonDecode(corpo) as Map<String, dynamic>)['eu'];
      return eu is Map && '${eu['email']}'.toLowerCase() == login.toLowerCase();
    } catch (e) {
      return false;
    }
  }

  // Guarda o JSON do /sync/ nas tabelas locais.
  // Completo: cada tabela é recriada. Incremental: as linhas recebidas
  // substituem as antigas com a mesma chave; as secções indicadas em
  // seccoes_completas são recriadas.
  Future<void> guardarDadosSync(Map<String, dynamic> json) async {
    final completo = json['completo'] != false;
    final completas = <String>{};
    final lista = json['seccoes_completas'];
    if (lista is List) {
      for (final s in lista) {
        completas.add('$s');
      }
    }
    // Trabalhos que mudaram (para substituir as suas notas, execuções, ...)
    final idsTrabalhos = <Object?>[];
    final trabalhos = json['trabalhos'];
    if (trabalhos is List) {
      for (final t in trabalhos) {
        if (t is Map) idsTrabalhos.add(t['id_encomenda_tipo']);
      }
    }

    for (final seccao in seccoesSync) {
      final linhas = json[seccao];
      final lista = linhas is List ? linhas : [];
      final tabela = tabelaDaSeccao(seccao);
      if (completo || completas.contains(seccao)) {
        await _guardarSeccao(tabela, lista);
      } else if (seccoesDoTrabalho.contains(seccao)) {
        await _juntarSeccao(tabela, lista, 'id_encomenda_tipo', idsTrabalhos);
      } else {
        final chave = chavesSync[seccao] ?? 'id';
        final ids = <Object?>[];
        for (final l in lista) {
          if (l is Map) ids.add(l[chave]);
        }
        await _juntarSeccao(tabela, lista, chave, ids);
      }
    }
  }

  // Apaga as linhas antigas (chave em ids) e insere as novas
  Future<void> _juntarSeccao(
    String tabela,
    List linhas,
    String chave,
    List<Object?> ids,
  ) async {
    if (linhas.isEmpty && ids.isEmpty) return;
    final bd = await database;
    await _garantirColunas(tabela, linhas, [chave]);
    for (final id in ids) {
      await bd.rawDelete('DELETE FROM "$tabela" WHERE "$chave" = ?', [id]);
    }
    for (final linha in linhas) {
      if (linha is Map) await _inserirLinha(tabela, linha);
    }
  }

  // Cria a tabela (se não existir) e acrescenta as colunas que faltem
  Future<Set<String>> _garantirColunas(
    String tabela,
    List linhas,
    List<String> extra,
  ) async {
    final bd = await database;
    final novas = <String>{...extra};
    for (final linha in linhas) {
      if (linha is Map) {
        for (final c in linha.keys) {
          novas.add('$c');
        }
      }
    }
    final info = await bd.rawQuery('PRAGMA table_info("$tabela")');
    final existentes = <String>{};
    for (final c in info) {
      existentes.add('${c['name']}');
    }
    if (existentes.isEmpty) {
      final definicao = novas.map((c) => '"$c"').join(', ');
      await bd.execute('CREATE TABLE "$tabela" ($definicao)');
      return novas;
    }
    for (final c in novas) {
      if (!existentes.contains(c)) {
        await bd.execute('ALTER TABLE "$tabela" ADD COLUMN "$c"');
        existentes.add(c);
      }
    }
    return existentes;
  }

  Future<void> _inserirLinha(String tabela, Map linha) async {
    final bd = await database;
    final valores = <String, Object?>{};
    for (final entrada in linha.entries) {
      valores['"${entrada.key}"'] = _valorParaGuardar(entrada.value);
    }
    await bd.insert('"$tabela"', valores);
  }

  // Recria a tabela com as colunas que aparecem na secção do JSON
  Future<void> _guardarSeccao(String tabela, List linhas) async {
    final bd = await database;
    final colunas = <String>{};
    for (final linha in linhas) {
      if (linha is Map) {
        for (final chave in linha.keys) {
          colunas.add(chave.toString());
        }
      }
    }

    await bd.execute('DROP TABLE IF EXISTS "$tabela"');
    if (colunas.isEmpty) {
      await bd.execute('CREATE TABLE "$tabela" (vazia TEXT)');
      return;
    }
    final definicao = colunas.map((c) => '"$c"').join(', ');
    await bd.execute('CREATE TABLE "$tabela" ($definicao)');

    for (final linha in linhas) {
      if (linha is! Map) continue;
      final valores = <String, Object?>{};
      for (final coluna in colunas) {
        valores['"$coluna"'] = _valorParaGuardar(linha[coluna]);
      }
      await bd.insert('"$tabela"', valores);
    }
  }

  // ---------------- Alterações locais (antes de enviar) ----------------

  // Insere uma linha numa tabela do /sync/ (ex.: uma nota acabada de escrever)
  Future<void> inserirLocal(String tabela, Map<String, Object?> linha) async {
    await _garantirColunas(tabela, [linha], []);
    await _inserirLinha(tabela, linha);
  }

  // Altera as linhas com chave = id (só as colunas que já existem)
  Future<void> alterarLocal(
    String tabela,
    Map<String, Object?> valores,
    String chave,
    Object? id,
  ) async {
    final bd = await database;
    final colunas = await _garantirColunas(tabela, [valores], [chave]);
    final validos = <String, Object?>{};
    for (final e in valores.entries) {
      if (colunas.contains(e.key)) {
        validos['"${e.key}"'] = _valorParaGuardar(e.value);
      }
    }
    if (validos.isEmpty) return;
    if (id == null) {
      await bd.update('"$tabela"', validos);
    } else {
      await bd.update(
        '"$tabela"',
        validos,
        where: '"$chave" = ?',
        whereArgs: [id],
      );
    }
  }

  // ---------------- Envios pendentes (padrão outbox) ----------------

  // Regista uma alteração para enviar à API (pendente_envio = 1).
  // temporarios: linhas criadas só no telemóvel ("tabela:coluna:id"),
  // apagadas quando a API aceita (o /sync/ traz as verdadeiras).
  Future<int> registarEnvio({
    required String rota,
    required Map<String, Object?> corpo,
    required String descricao,
    List<String> temporarios = const [],
    int? execucaoTemporaria,
    List<int> trabalhosTemporarios = const [],
  }) async {
    final ativo = await obterUtilizadorAtivo();
    final bd = await database;
    final id = await bd.insert('envios_pendentes', {
      'login': ativo?['login'] ?? '',
      'rota': rota,
      'corpo': jsonEncode(corpo),
      'descricao': descricao,
      'temporarios': jsonEncode(temporarios),
      'execucao_temporaria': execucaoTemporaria,
      'trabalhos_temporarios': jsonEncode(trabalhosTemporarios),
      'criado_em': DateTime.now().toIso8601String(),
      'pendente_envio': 1,
    });
    await atualizarPorEnviar();
    return id;
  }

  // Envia por ordem as alterações pendentes do utilizador ativo.
  // - Aceite: pendente_envio = 0 e apagam-se as linhas temporárias.
  // - Sem rede ou erro do servidor (5xx): fica pendente e pára.
  // - Recusada pela API (4xx): sai da fila com a mensagem de erro e o
  //   próximo /sync/ passa a ser completo, para desfazer a alteração local.
  Future<void> enviarPendentes() async {
    final ativo = await obterUtilizadorAtivo();
    if (ativo == null) return;
    final token = ativo['token'] as String?;
    final bd = await database;
    final pendentes = await bd.rawQuery(
      'SELECT * FROM envios_pendentes '
      'WHERE pendente_envio = 1 AND login = ? ORDER BY id',
      [ativo['login']],
    );
    // Ids temporários de etapas assumidas offline -> ids verdadeiros
    final idsVerdadeiros = <String, String>{};
    for (final envio in pendentes) {
      final id = envio['id'] as int;
      var rota = envio['rota'] as String;
      var textoCorpo = envio['corpo'] as String;
      for (final par in idsVerdadeiros.entries) {
        rota = rota.replaceAll(par.key, par.value);
        textoCorpo = textoCorpo.replaceAll(par.key, par.value);
      }
      final corpo = jsonDecode(textoCorpo) as Map<String, dynamic>;
      final ResultadoEnvio resultado;
      try {
        resultado = corpo['multipart'] == true
            ? await _enviarFicheiro(token ?? '', rota, corpo)
            : await const Servidor(
                url: urlApi,
              ).enviarPedido(token, rota, corpo);
      } catch (e) {
        Servidor.ultimaResposta = e.toString();
        return; // sem rede: tenta outra vez na próxima sincronização
      }
      if (resultado.codigo >= 500) return;

      if (resultado.codigo >= 400) {
        await bd.rawUpdate(
          'UPDATE envios_pendentes SET pendente_envio = 0, erro = ? '
          'WHERE id = ?',
          [resultado.mensagem, id],
        );
        await bd.rawUpdate(
          'UPDATE utilizadores SET ultima_sincronizacao = NULL WHERE login = ?',
          [ativo['login']],
        );
        continue;
      }

      await bd.rawUpdate(
        'UPDATE envios_pendentes SET pendente_envio = 0, resposta = ? '
        'WHERE id = ?',
        [jsonEncode(resultado.dados), id],
      );
      // A etapa assumida offline tinha um id temporário: os envios seguintes
      // que a usam passam a usar o id verdadeiro
      final temporaria = envio['execucao_temporaria'];
      final verdadeira = resultado.dados['id_execucao'];
      // Encomenda criada offline: os trabalhos temporários passam a ter os
      // ids verdadeiros nos envios seguintes (ex.: ficheiros do passo 3)
      final temporarios = envio['trabalhos_temporarios'] as String?;
      final verdadeiros = resultado.dados['trabalhos'];
      if (temporarios != null && verdadeiros is List) {
        final lista = jsonDecode(temporarios) as List;
        for (var i = 0; i < lista.length && i < verdadeiros.length; i++) {
          final de = '"trabalho_id":${lista[i]}';
          final para = '"trabalho_id":${verdadeiros[i]}';
          idsVerdadeiros[de] = para;
          await bd.rawUpdate(
            'UPDATE envios_pendentes SET corpo = REPLACE(corpo, ?, ?) '
            'WHERE pendente_envio = 1',
            [de, para],
          );
        }
      }
      if (temporaria != null && verdadeira != null) {
        idsVerdadeiros['/execucoes/$temporaria/'] = '/execucoes/$verdadeira/';
        await bd.rawUpdate(
          'UPDATE envios_pendentes SET rota = REPLACE(rota, ?, ?) '
          'WHERE pendente_envio = 1',
          ['/execucoes/$temporaria/', '/execucoes/$verdadeira/'],
        );
      }
      await _apagarTemporarios(envio['temporarios'] as String?);
    }
  }

  // Envio de um ficheiro (multipart). A cópia local é apagada depois de
  // aceite: o conteúdo volta a vir da API quando for aberto.
  Future<ResultadoEnvio> _enviarFicheiro(
    String token,
    String rota,
    Map<String, dynamic> corpo,
  ) async {
    final local = File(corpo['caminho'] as String);
    if (!await local.exists()) {
      return const ResultadoEnvio(
        400,
        {},
        'O ficheiro já não existe no telemóvel.',
      );
    }
    final aceite = await const Ficheiro().enviar(
      '$urlApi$rota',
      token,
      local,
      trabalhoId: corpo['trabalho_id'] as int,
      nome: corpo['nome'] as String,
      tipo: corpo['tipo'] as String,
      visibilidade: corpo['visibilidade'] as String,
    );
    if (!aceite) {
      return const ResultadoEnvio(
        400,
        {},
        'O ficheiro não foi aceite pelo servidor.',
      );
    }
    await local.delete();
    return const ResultadoEnvio(201, {}, '');
  }

  Future<void> _apagarTemporarios(String? texto) async {
    if (texto == null) return;
    final bd = await database;
    for (final item in jsonDecode(texto) as List) {
      final partes = '$item'.split(':');
      if (partes.length != 3) continue;
      try {
        await bd.rawDelete(
          'DELETE FROM "${partes[0]}" WHERE "${partes[1]}" = ?',
          [int.tryParse(partes[2]) ?? partes[2]],
        );
      } catch (e) {
        // A tabela já foi recriada pelo /sync/
        continue;
      }
    }
  }

  // Estado de um envio: pendente_envio, erro e resposta da API
  Future<Map<String, Object?>?> estadoEnvio(int id) async {
    final bd = await database;
    final linhas = await bd.rawQuery(
      'SELECT * FROM envios_pendentes WHERE id = ?',
      [id],
    );
    return linhas.isEmpty ? null : linhas.first;
  }

  // ---------------- Fila de fotografias (Aula 12) ----------------

  // Uma fotografia nova nunca existiu no servidor (não tem id), por isso
  // fica numa tabela só local. Estar na tabela = por enviar; quando o
  // servidor a aceita, a linha é apagada.
  Future<void> _criarTabelaFotosPendentes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fotos_pendentes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        trabalho_id INTEGER,
        caminho_local TEXT,
        tipo TEXT,
        visibilidade TEXT,
        criado_em TEXT
      )
    ''');
  }

  Future<int> guardarFotoPendente({
    required int trabalhoId,
    required String caminhoLocal,
    required String tipo,
    required String visibilidade,
  }) async {
    final bd = await database;
    final id = await bd.rawInsert(
      'INSERT INTO fotos_pendentes '
      '(trabalho_id, caminho_local, tipo, '
      'visibilidade, criado_em) VALUES (?, ?, ?, ?, ?)',
      [
        trabalhoId,
        caminhoLocal,
        tipo,
        visibilidade,
        DateTime.now().toIso8601String(),
      ],
    );
    await atualizarPorEnviar();
    return id;
  }

  Future<List<Map<String, Object?>>> obterFotosPendentes() async {
    final bd = await database;
    return bd.rawQuery('SELECT * FROM fotos_pendentes ORDER BY id');
  }

  Future<void> removerFotoPendente(int id) async {
    final bd = await database;
    await bd.rawDelete('DELETE FROM fotos_pendentes WHERE id = ?', [id]);
  }

  // Envia a fila (chamado em cada sincronização, antes do /sync/).
  // Sem rede ou recusada, a foto fica na fila para a próxima tentativa.
  Future<void> enviarFotosPendentes() async {
    final ativo = await obterUtilizadorAtivo();
    final token = ativo?['token'] as String?;
    if (token == null) return;
    final pendentes = await obterFotosPendentes();
    for (final foto in pendentes) {
      final caminho = foto['caminho_local'] as String;
      final local = File(caminho);
      if (!await local.exists()) {
        await removerFotoPendente(foto['id'] as int);
        continue;
      }
      bool ok;
      try {
        ok = await const Ficheiro().enviar(
          '$urlApi/ficheiros/',
          token,
          local,
          trabalhoId: foto['trabalho_id'] as int,
          nome: caminho.split('/').last,
          tipo: foto['tipo'] as String,
          visibilidade: foto['visibilidade'] as String,
        );
      } catch (e) {
        return; // sem rede: tenta-se na próxima sincronização
      }
      if (ok) await removerFotoPendente(foto['id'] as int);
    }
  }

  // Conta o que falta enviar do utilizador ativo (alterações + fotos)
  Future<void> atualizarPorEnviar() async {
    try {
      final ativo = await obterUtilizadorAtivo();
      final bd = await database;
      final envios = await bd.rawQuery(
        'SELECT COUNT(*) AS total FROM envios_pendentes '
        'WHERE pendente_envio = 1 AND login = ?',
        [ativo?['login'] ?? ''],
      );
      final fotos = await bd.rawQuery(
        'SELECT COUNT(*) AS total FROM fotos_pendentes',
      );
      porEnviar.value =
          (envios.first['total'] as int) + (fotos.first['total'] as int);
    } catch (e) {
      porEnviar.value = 0;
    }
  }

  Future<int> contarPendentes() async {
    final bd = await database;
    final r = await bd.rawQuery(
      'SELECT COUNT(*) AS total FROM envios_pendentes WHERE pendente_envio = 1',
    );
    return r.first['total'] as int;
  }

  // Listas e objetos são guardados como texto JSON; true/false como 1/0
  Object? _valorParaGuardar(Object? valor) {
    if (valor == null || valor is num || valor is String) return valor;
    if (valor is bool) return valor ? 1 : 0;
    return jsonEncode(valor);
  }

  Future<void> guardarResposta(String rota, String corpo) async {
    final bd = await database;
    await bd.insert('respostas_api', {
      'rota': rota,
      'corpo': corpo,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> obterResposta(String rota) async {
    final bd = await database;
    final resultado = await bd.rawQuery(
      'SELECT corpo FROM respostas_api WHERE rota = ?',
      [rota],
    );
    if (resultado.isEmpty) return null;
    return resultado.first['corpo'] as String?;
  }

  // ---------------- Leitura das tabelas locais ----------------

  // Número de linhas de cada tabela sincronizada (0 se ainda não existir)
  Future<Map<String, int>> contarLinhas() async {
    final bd = await database;
    final contagem = <String, int>{};
    for (final seccao in seccoesSync) {
      final tabela = tabelaDaSeccao(seccao);
      try {
        final resultado = await bd.rawQuery(
          'SELECT COUNT(*) AS total FROM "$tabela"',
        );
        contagem[tabela] = resultado.first['total'] as int;
      } catch (e) {
        contagem[tabela] = 0;
      }
    }
    return contagem;
  }

  Future<List<Map<String, Object?>>> lerTabela(String tabela) async {
    final bd = await database;
    try {
      return await bd.rawQuery('SELECT * FROM "$tabela"');
    } catch (e) {
      return [];
    }
  }

  // Trabalhos com o nome do paciente
  Future<List<Map<String, Object?>>> trabalhosComPaciente() async {
    final bd = await database;
    try {
      return await bd.rawQuery('''
        SELECT t.*, p.nome AS nome_paciente
        FROM trabalhos t
        LEFT JOIN pacientes p
          ON CAST(p.id_paciente AS TEXT) = CAST(t.id_paciente AS TEXT)
      ''');
    } catch (e) {
      // Se a tabela de pacientes não tiver as colunas esperadas
      return lerTabela('trabalhos');
    }
  }
}
