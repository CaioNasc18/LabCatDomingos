import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../widgets/widgets_comuns.dart';

import '../modelos/encomenda.dart';
import '../modelos/nota.dart';
import '../modelos/notificacao.dart';
import '../modelos/trabalho.dart';
import '../modelos/ficheiro_trabalho.dart';
import 'basededados.dart';
import 'dados_locais.dart';
import 'ficheiro.dart';
import 'preferencias_notificacoes.dart';

/*
PESSOA 1 (Neru) — Classe Servidor: encapsula o acesso à API.
O url é recebido no construtor.

Leituras: vêm dos dados locais (tabelas SQLite preenchidas pelo /sync/),
por isso funcionam sem rede.
Escritas (padrão outbox, Aula 10): a alteração grava-se primeiro nas
tabelas locais e fica em envios_pendentes; a seguir tenta-se enviar à API.
Sem rede, fica guardada e é enviada na próxima sincronização.

Regra do grupo: só a Pessoa 1 (Neru) altera este ficheiro.
*/

// Endereços das APIs (só se muda a linha do urlApi)
// urlRender: a nossa API (Node + Express) depois do deploy no Render.
// urlLocal: a API a correr no computador (npm start), vista do emulador Android.
const String urlRender = 'https://labcatdomingos-api.onrender.com';
const String urlLocal = 'http://10.0.2.2:3000';
const String urlApi = urlRender;

// Tempo máximo de espera (o Render gratuito pode demorar a "acordar")
const Duration tempoMaximo = Duration(seconds: 60);

class Servidor {
  const Servidor({required this.url});

  final String url;

  // Última resposta recebida (código e corpo), para mostrar em caso de erro
  static String ultimaResposta = '';

  Map<String, String> _cabecalhos(String? token) {
    final cabecalhos = <String, String>{'Content-Type': 'application/json'};
    if (token != null) {
      cabecalhos['Authorization'] = 'Bearer $token';
    }
    return cabecalhos;
  }

  // POST /login/: devolve token, utilizador_id, nome, perfil e
  // cliente_id, ou null se o email/password não forem aceites.
  // Sem rede, lança uma exceção (tratada no ecrã de login).
  Future<Map<String, dynamic>?> login(String email, String password) async {
    final resultado = await http
        .post(
          Uri.parse('$url/login/'),
          headers: _cabecalhos(null),
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(tempoMaximo);
    ultimaResposta = '${resultado.statusCode}: ${resultado.body}';
    if (resultado.statusCode != 200) {
      return null;
    }
    return jsonDecode(utf8.decode(resultado.bodyBytes)) as Map<String, dynamic>;
  }

  // DELETE /logout/: invalida o token no servidor
  Future<void> logout(String token) async {
    final resultado = await http
        .delete(Uri.parse('$url/logout/'), headers: _cabecalhos(token))
        .timeout(tempoMaximo);
    ultimaResposta = '${resultado.statusCode}: ${resultado.body}';
  }

  // GET /sync/: todos os dados a que o utilizador tem acesso.
  // Devolve o texto JSON (para poder ser mostrado e guardado) ou null.
  // GET /sync/ (Aula 10): com desde, só traz o que mudou desde essa data
  Future<String?> sync(String token, {String? desde}) async {
    final query = desde != null
        ? '?desde=${Uri.encodeQueryComponent(desde)}'
        : '';
    final resultado = await http
        .get(Uri.parse('$url/sync/$query'), headers: _cabecalhos(token))
        .timeout(tempoMaximo);
    final corpo = utf8.decode(resultado.bodyBytes);
    ultimaResposta =
        '${resultado.statusCode}: '
        '${corpo.length > 300 ? corpo.substring(0, 300) : corpo}';
    if (resultado.statusCode != 200) {
      return null;
    }
    return corpo;
  }

  // ---------------- Escrita na API ----------------

  // POST de um envio pendente. Lança exceção se não houver rede.
  Future<ResultadoEnvio> enviarPedido(
    String? token,
    String rota,
    Map<String, dynamic> corpo,
  ) async {
    final resultado = await http
        .post(
          Uri.parse('$url$rota'),
          headers: _cabecalhos(token),
          body: jsonEncode(corpo),
        )
        .timeout(tempoMaximo);
    final texto = utf8.decode(resultado.bodyBytes);
    ultimaResposta = '${resultado.statusCode}: $texto';
    Map<String, dynamic> dados = {};
    if (texto.isNotEmpty) {
      try {
        dados = jsonDecode(texto) as Map<String, dynamic>;
      } catch (e) {
        dados = {};
      }
    }
    var mensagem = '${dados['erro'] ?? 'Erro ${resultado.statusCode}.'}';
    if (resultado.statusCode == 401) {
      mensagem = 'A sessão expirou. Saia e volte a entrar.';
    }
    return ResultadoEnvio(resultado.statusCode, dados, mensagem);
  }

  // Regista o envio (outbox), sincroniza e diz como correu:
  //   - aceite: devolve a resposta da API;
  //   - recusado: lança ErroApi com a mensagem da API;
  //   - sem rede: avisa que ficou guardado e devolve null.
  Future<Map<String, dynamic>?> _registarEEnviar({
    required String rota,
    required Map<String, Object?> corpo,
    required String descricao,
    List<String> temporarios = const [],
    int? execucaoTemporaria,
  }) async {
    final id = await Basededados().registarEnvio(
      rota: rota,
      corpo: corpo,
      descricao: descricao,
      temporarios: temporarios,
      execucaoTemporaria: execucaoTemporaria,
    );
    return _enviarEConfirmar(id);
  }

  // Sincroniza (o que envia os pendentes) e vê como correu o envio "id"
  Future<Map<String, dynamic>?> _enviarEConfirmar(int id) async {
    final bd = Basededados();
    await bd.sincronizar();
    var estado = await bd.estadoEnvio(id);
    if (estado?['pendente_envio'] == 1) {
      // Pode ter apanhado uma sincronização que já estava a meio
      await bd.sincronizar();
      estado = await bd.estadoEnvio(id);
    }
    if (estado == null) return null;
    if (estado['erro'] != null) {
      throw ErroApi('${estado['erro']}');
    }
    if (estado['pendente_envio'] == 1) {
      avisar(
        'Sem ligação: a alteração ficou guardada no telemóvel '
        'e será enviada quando houver rede.',
      );
      return null;
    }
    final resposta = estado['resposta'] as String?;
    return resposta == null ? {} : jsonDecode(resposta) as Map<String, dynamic>;
  }

  // Id temporário (negativo) para linhas criadas só no telemóvel
  static int _ultimoTemporario = 0;
  int _idTemporario() {
    var id = -(DateTime.now().millisecondsSinceEpoch % 1000000000);
    if (id >= _ultimoTemporario) id = _ultimoTemporario - 1;
    _ultimoTemporario = id;
    return id;
  }

  // Hora atual em UTC, no formato da base de dados
  String _agoraUtc() => DateTime.now()
      .toUtc()
      .toIso8601String()
      .replaceFirst('T', ' ')
      .substring(0, 19);

  String agora() {
    final d = DateTime.now();
    String doisDigitos(int n) => n < 10 ? '0$n' : '$n';
    return '${doisDigitos(d.day)}/${doisDigitos(d.month)}/${d.year} '
        '${doisDigitos(d.hour)}:${doisDigitos(d.minute)}';
  }

  // ---------------- Encomendas (cliente) ----------------

  Future<List<Encomenda>> encomendasDoCliente() async {
    return DadosLocais.encomendas;
  }

  Future<Encomenda> encomenda(String codigo) async {
    return _procurarEncomenda(codigo);
  }

  Encomenda _procurarEncomenda(String codigo) {
    for (final e in DadosLocais.encomendas) {
      if (e.codigo == codigo) {
        return e;
      }
    }
    throw StateError('Encomenda $codigo não existe.');
  }

  Future<List<Trabalho>> trabalhosDaEncomenda(String codigo) async {
    return _trabalhosDe(codigo);
  }

  List<Trabalho> _trabalhosDe(String codigo) {
    final lista = <Trabalho>[];
    for (final t in DadosLocais.trabalhos) {
      if (t.codigoEncomenda == codigo) {
        lista.add(t);
      }
    }
    return lista;
  }

  // Estado de um trabalho tal como o cliente o vê (sem etapas)
  String estadoParaCliente(Trabalho t) => t.estadoCliente;

  // Estado global de uma encomenda (calculado na BD)
  String estadoEncomenda(String codigo) {
    for (final e in DadosLocais.encomendas) {
      if (e.codigo == codigo) return e.estado;
    }
    return '';
  }

  // Texto com os tipos de trabalho (ex.: 'Coroa Zr. + Goteira de Bruxismo')
  String resumoTrabalhos(String codigo) {
    final tipos = <String>[];
    for (final t in _trabalhosDe(codigo)) {
      tipos.add(t.tipo);
    }
    return tipos.join(' + ');
  }

  Future<List<Nota>> notasDaEncomenda(
    String codigo, {
    required bool soVisiveisCliente,
  }) async {
    final lista = <Nota>[];
    for (final n in DadosLocais.notas) {
      if (n.codigoEncomenda == codigo &&
          (!soVisiveisCliente || n.visivelCliente)) {
        lista.add(n);
      }
    }
    return lista;
  }

  // dd/mm/aaaa -> aaaa-mm-dd (formato da API)
  String? _dataParaApi(String data) {
    final partes = data.split('/');
    if (partes.length != 3) return null;
    return '${partes[2]}-${partes[1]}-${partes[0]}';
  }

  // Cria a encomenda e os respetivos trabalhos. Devolve o código.
  // Sem rede, a encomenda aparece logo na lista com o código "Por enviar".
  Future<String> criarEncomenda({
    required String medico,
    required String paciente,
    required int idadePaciente,
    String sexoPaciente = '',
    required String cor,
    required String proximaConsulta,
    required String notaExtra,
    required List<String> ficheiros,
    required List<Trabalho> novosTrabalhos,
    int? idCliente, // só o administrador indica a clínica
  }) async {
    final bd = Basededados();
    final idEncomenda = _idTemporario();
    final idPaciente = _idTemporario();
    final idMedico = _idTemporario();
    final codigo = 'Por enviar ${-idEncomenda % 1000}';
    final consulta = _dataParaApi(proximaConsulta);
    final temporarios = <String>[
      'encomendas:id_encomenda:$idEncomenda',
      'pacientes:id_paciente:$idPaciente',
      'medicos:id_medico:$idMedico',
    ];

    // 1. Grava no telemóvel
    await bd.inserirLocal('encomendas', {
      'id_encomenda': idEncomenda,
      'codigo': codigo,
      'id_cliente': idCliente ?? DadosLocais.idCliente,
      'id_medico': idMedico,
      'id_paciente': idPaciente,
      'estado': DadosLocais.eCliente ? 'Por iniciar' : 'Em avaliação',
      'data_criacao': _agoraUtc(),
      'data_limite': null,
      'observacoes': notaExtra.isEmpty ? null : notaExtra,
    });
    await bd.inserirLocal('pacientes', {
      'id_paciente': idPaciente,
      'nome': paciente,
      'idade': idadePaciente,
      'sexo': sexoPaciente.isEmpty ? null : sexoPaciente.substring(0, 1),
    });
    await bd.inserirLocal('medicos', {
      'id_medico': idMedico,
      'cedula_profissional': medico,
    });

    final trabalhosApi = <Map<String, Object?>>[];
    final idsTrabalhos = <int>[];
    for (final t in novosTrabalhos) {
      final dentes = <int>[];
      for (final d in t.dentes.split(',')) {
        final n = int.tryParse(d.trim());
        if (n != null) dentes.add(n);
      }
      final idTrabalho = _idTemporario();
      idsTrabalhos.add(idTrabalho);
      temporarios.add('trabalhos:id_encomenda_tipo:$idTrabalho');
      temporarios.add('trabalho_dentes:id_encomenda_tipo:$idTrabalho');
      await bd.inserirLocal('trabalhos', {
        'id_encomenda_tipo': idTrabalho,
        'id_encomenda': idEncomenda,
        'codigo': codigo,
        'id_tipo_trabalho': DadosLocais.idsTipos[t.tipo],
        'tipo_trabalho': t.tipo,
        'estado': DadosLocais.eCliente ? 'Por iniciar' : 'Em avaliação',
        'natureza': t.natureza,
        'cor': cor,
        'data_prevista_consulta': consulta,
        'id_paciente': idPaciente,
        'data_limite': null,
      });
      for (final d in dentes) {
        await bd.inserirLocal('trabalho_dentes', {
          'id_encomenda_tipo': idTrabalho,
          'numero_dente': d,
        });
      }
      trabalhosApi.add({
        'id_tipo_trabalho': DadosLocais.idsTipos[t.tipo],
        'natureza': t.natureza,
        'cor': cor,
        'data_prevista_consulta': consulta,
        'dentes': dentes,
      });
    }

    // 2. Regista o envio da encomenda e, a seguir, o de cada ficheiro
    //    (ligado ao primeiro trabalho; o id temporário é trocado pelo
    //    verdadeiro quando a encomenda for aceite pela API)
    final bd2 = Basededados();
    final idEnvio = await bd2.registarEnvio(
      rota: '/encomendas/',
      descricao: 'Nova encomenda (${paciente.trim()})',
      temporarios: temporarios,
      trabalhosTemporarios: idsTrabalhos,
      corpo: {
        'paciente': {
          'nome': paciente,
          'idade': idadePaciente,
          'sexo': sexoPaciente.isEmpty ? null : sexoPaciente.substring(0, 1),
        },
        'cedula_medico': medico,
        if (idCliente != null) 'id_cliente': idCliente,
        'observacoes': notaExtra.isEmpty ? null : notaExtra,
        'trabalhos': trabalhosApi,
      },
    );
    for (final caminho in ficheiros) {
      await _registarFicheiro(
        idTrabalho: idsTrabalhos.first,
        local: File(caminho),
        visivelCliente: true,
      );
    }
    // 3. Envia (ou fica pendente)
    final resposta = await _enviarEConfirmar(idEnvio);
    return resposta?['codigo'] == null ? codigo : '${resposta!['codigo']}';
  }

  // ---------------- Trabalhos (colaborador) ----------------

  // Pode ser assumido: aceite, sem etapa em curso e não reservado para outro.
  // Um trabalho concluído (ainda não entregue) continua disponível para a
  // faturação e o envio final.
  bool podeAssumir(Trabalho t) {
    if (t.idExecucao != null) return false;
    if (t.responsavel != null && t.responsavel != colaboradorAtual) {
      return false;
    }
    return t.estado == EstadoTrabalho.disponivel ||
        (t.estado == EstadoTrabalho.concluido && t.estadoApi == 'Concluído');
  }

  Future<List<Trabalho>> trabalhosDisponiveis() async {
    final lista = <Trabalho>[];
    for (final t in DadosLocais.trabalhos) {
      if (t.responsavel == null && podeAssumir(t)) {
        lista.add(t);
      }
    }
    return lista;
  }

  // Trabalhos atribuídos ao colaborador: em execução, em espera ou
  // encaminhados para ele (ainda por assumir)
  Future<List<Trabalho>> meusTrabalhos() async {
    final lista = <Trabalho>[];
    for (final t in DadosLocais.trabalhos) {
      if (t.responsavel == colaboradorAtual &&
          (t.estado == EstadoTrabalho.execucao ||
              t.estado == EstadoTrabalho.espera ||
              t.estado == EstadoTrabalho.disponivel)) {
        lista.add(t);
      }
    }
    return lista;
  }

  // Etapas concluídas pelo colaborador (todas as encomendas)
  Future<int> totalConcluidos() async {
    var total = 0;
    for (final t in DadosLocais.trabalhos) {
      for (final c in t.concluidas) {
        if (c.colaborador == colaboradorAtual) total++;
      }
    }
    return total;
  }

  Encomenda encomendaDoTrabalho(Trabalho t) =>
      _procurarEncomenda(t.codigoEncomenda);

  // Texto da etapa para mostrar nas listas. Um trabalho disponível não tem
  // uma etapa escolhida: todas as que faltam ficam disponíveis.
  String textoEtapa(Trabalho t) {
    if (t.estado == EstadoTrabalho.avaliacao) {
      return 'Por aceitar';
    }
    if (t.responsavel == null && podeAssumir(t)) {
      final n = etapasPorExecutar(t).length;
      return n == 1 ? '1 etapa por fazer' : '$n etapas por fazer';
    }
    if (t.etapa.isEmpty) return 'Etapa a escolher';
    return t.etapa;
  }

  // Etapas que ainda não foram feitas neste trabalho.
  // Faturação e envio final só aparecem com o trabalho concluído (regra da BD).
  List<String> etapasPorExecutar(Trabalho t) {
    final lista = <String>[];
    for (final e in DadosLocais.etapasDoTipo(t.idTipo)) {
      final etapa = '${e['nome']}';
      var feita = false;
      for (final c in t.concluidas) {
        if (c.etapa == etapa) {
          feita = true;
        }
      }
      final soNoFim =
          etapa == 'Faturação' || etapa == 'Embalamento e envio final';
      if (soNoFim && t.estadoApi != 'Concluído') continue;
      // A etapa em curso não conta (já está a ser feita)
      final emCurso = t.idExecucao != null && etapa == t.etapa;
      if (!feita && !emCurso) {
        lista.add(etapa);
      }
    }
    return lista;
  }

  List<String> listaColaboradores() => DadosLocais.nomesColaboradores();

  Future<void> assumirTrabalho(Trabalho t, String etapa) async {
    final idEtapa = DadosLocais.idDaEtapa(t.idTipo, etapa);
    if (idEtapa == null) {
      throw const ErroApi('Escolha uma etapa.');
    }
    final idExecucao = _idTemporario();
    final bd = Basededados();
    await bd.inserirLocal('execucoes', {
      'id_execucao': idExecucao,
      'id_encomenda_tipo': t.id,
      'id_etapa': idEtapa,
      'etapa': etapa,
      'id_colaborador': DadosLocais.idColaborador,
      'colaborador': colaboradorAtual,
      'data_inicio': _agoraUtc(),
      'data_fim': null,
      'estado_execucao': 'Em curso',
    });
    if (t.estadoApi == 'Por iniciar' || t.estadoApi == 'Em prova') {
      await bd.alterarLocal(
        'trabalhos',
        {
          'estado': etapa == 'Embalamento e envio p/ prova'
              ? 'Em prova'
              : 'Em processamento',
        },
        'id_encomenda_tipo',
        t.id,
      );
    }
    await _registarEEnviar(
      rota: '/trabalhos/${t.id}/assumir',
      corpo: {'id_etapa': idEtapa},
      descricao: 'Assumir ${t.tipo} ($etapa)',
      temporarios: ['execucoes:id_execucao:$idExecucao'],
      execucaoTemporaria: idExecucao,
    );
  }

  Future<void> adicionarNota(Nota nota) async {
    var idTrabalho = nota.idTrabalho;
    if (idTrabalho == 0) {
      for (final t in _trabalhosDe(nota.codigoEncomenda)) {
        if (t.tipo == nota.trabalho) idTrabalho = t.id;
      }
    }
    final idNota = _idTemporario();
    final visibilidade = nota.visivelCliente ? 'cliente' : 'interna';
    await Basededados().inserirLocal('notas', {
      'id_nota': idNota,
      'id_encomenda_tipo': idTrabalho,
      'conteudo': nota.texto,
      'visibilidade': visibilidade,
      'data_criacao': _agoraUtc(),
      // O cliente aparece com o nome da clínica; o colaborador com o seu
      'autor': DadosLocais.perfil == 'cliente'
          ? clienteAtual
          : colaboradorAtual,
    });
    await _registarEEnviar(
      rota: '/trabalhos/$idTrabalho/notas',
      corpo: {'conteudo': nota.texto, 'visibilidade': visibilidade},
      descricao: 'Nota em ${nota.trabalho}',
      temporarios: ['notas:id_nota:$idNota'],
    );
  }

  // Termina a etapa atual.
  // Com colaborador: encaminha para ele, na proximaEtapa.
  // Sem colaborador: o trabalho fica disponível com todas as etapas que
  // faltam (quem o assumir escolhe a etapa).
  Future<void> finalizarEtapa(
    Trabalho t, {
    String proximaEtapa = '',
    String? colaborador,
    String observacoes = '',
  }) async {
    final idExecucao = t.idExecucao;
    if (idExecucao == null) {
      throw const ErroApi('Este trabalho não tem nenhuma etapa em curso.');
    }
    final idSeguinte = colaborador == null
        ? null
        : DadosLocais.idDoColaborador(colaborador);
    final idEtapaSeguinte = proximaEtapa.isEmpty
        ? null
        : DadosLocais.idDaEtapa(t.idTipo, proximaEtapa);
    await Basededados().alterarLocal(
      'execucoes',
      {
        'data_fim': _agoraUtc(),
        'estado_execucao': 'Concluída',
        'id_colaborador_seguinte': idSeguinte,
        'id_etapa_seguinte': idEtapaSeguinte,
        'observacoes': observacoes.isEmpty ? null : observacoes,
      },
      'id_execucao',
      idExecucao,
    );
    await _registarEEnviar(
      rota: '/execucoes/$idExecucao/concluir',
      corpo: {
        'id_colaborador_seguinte': idSeguinte,
        'id_etapa_seguinte': idEtapaSeguinte,
        'observacoes': observacoes.isEmpty ? null : observacoes,
      },
      descricao: colaborador == null
          ? 'Finalizar ${t.etapa} (${t.tipo})'
          : 'Encaminhar ${t.tipo} para $colaborador',
    );
  }

  Future<void> _mudarEstado(
    Trabalho t,
    String estado, [
    String justificacao = '',
  ]) async {
    await Basededados().alterarLocal(
      'trabalhos',
      {
        'estado': estado,
        'motivo_espera': estado == 'Em espera' ? justificacao : null,
      },
      'id_encomenda_tipo',
      t.id,
    );
    await _registarEEnviar(
      rota: '/trabalhos/${t.id}/estado',
      corpo: {
        'estado': estado,
        'justificacao': justificacao.isEmpty ? null : justificacao,
      },
      descricao: '${t.tipo}: $estado',
    );
  }

  // Retoma um trabalho em espera
  Future<void> retomarTrabalho(Trabalho t) async {
    await _mudarEstado(t, 'Em processamento');
  }

  Future<void> colocarEmEspera(Trabalho t, String motivo) async {
    await _mudarEstado(t, 'Em espera', motivo);
  }

  // Um trabalho pode ser concluído em qualquer etapa.
  // Se houver uma etapa em curso, termina-a primeiro.
  Future<void> concluirTrabalho(Trabalho t, String observacao) async {
    final idExecucao = t.idExecucao;
    if (idExecucao != null) {
      await Basededados().alterarLocal(
        'execucoes',
        {
          'data_fim': _agoraUtc(),
          'estado_execucao': 'Concluída',
          'observacoes': observacao.isEmpty ? null : observacao,
        },
        'id_execucao',
        idExecucao,
      );
      await Basededados().registarEnvio(
        rota: '/execucoes/$idExecucao/concluir',
        corpo: {'observacoes': observacao.isEmpty ? null : observacao},
        descricao: 'Finalizar ${t.etapa} (${t.tipo})',
      );
    } else if (observacao.isNotEmpty) {
      await adicionarNota(
        Nota(
          idTrabalho: t.id,
          codigoEncomenda: t.codigoEncomenda,
          trabalho: t.tipo,
          autor: colaboradorAtual,
          data: agora(),
          texto: observacao,
          visivelCliente: false,
        ),
      );
    }
    await _mudarEstado(t, 'Concluído');
  }

  // ---------------- Ficheiros (Aula 11) ----------------

  // Grava o ficheiro na tabela local e regista o envio (multipart) no outbox
  Future<int> _registarFicheiro({
    required int idTrabalho,
    required File local,
    required bool visivelCliente,
  }) async {
    final nome = nomeOriginal(local);
    final tipo = tipoDoFicheiro(nome);
    final visibilidade = DadosLocais.eCliente || visivelCliente
        ? 'cliente'
        : 'interna';
    final idTemporario = _idTemporario();
    await Basededados().inserirLocal('ficheiros', {
      'origem': 'pendente',
      'id': idTemporario,
      'id_encomenda_tipo': idTrabalho,
      'tipo_ficheiro': tipo,
      'ficheiro_path': nome,
      'nome': nome,
      'visibilidade': visibilidade,
      'data_upload': _agoraUtc(),
      'url': null,
      'caminho_local': local.path,
    });
    return Basededados().registarEnvio(
      rota: '/ficheiros/',
      descricao: 'Ficheiro $nome',
      temporarios: ['ficheiros:id:$idTemporario'],
      corpo: {
        'multipart': true,
        'caminho': local.path,
        'trabalho_id': idTrabalho,
        'nome': nome,
        'tipo': tipo,
        'visibilidade': visibilidade,
      },
    );
  }

  // Envia um ficheiro de um trabalho (gravado primeiro no telemóvel)
  Future<void> enviarFicheiro({
    required int idTrabalho,
    required File local,
    required bool visivelCliente,
  }) async {
    final id = await _registarFicheiro(
      idTrabalho: idTrabalho,
      local: local,
      visivelCliente: visivelCliente,
    );
    await _enviarEConfirmar(id);
  }

  // Ficheiros de um trabalho (só os que o utilizador pode ver)
  List<FicheiroTrabalho> ficheirosDoTrabalho(Trabalho t) {
    final lista = <FicheiroTrabalho>[];
    for (final e in DadosLocais.encomendas) {
      for (final f in e.ficheiros) {
        if (f.idTrabalho == t.id) lista.add(f);
      }
    }
    return lista;
  }

  // Devolve o ficheiro no telemóvel, descarregando-o se ainda não estiver cá
  Future<File> abrirFicheiro(FicheiroTrabalho f) async {
    final caminho = f.caminhoLocal;
    if (caminho != null && await File(caminho).exists()) {
      return File(caminho);
    }
    const ficheiro = Ficheiro();
    final guardado = await ficheiro.local(f.nomeLocal);
    if (guardado != null) return guardado;
    if (f.url == null) {
      throw const ErroApi('Este ficheiro não está disponível para transferir.');
    }
    final ativo = await Basededados().obterUtilizadorAtivo();
    try {
      return await ficheiro.descarregarDoTrabalho({
        'id': f.id,
        'nome': f.nome,
        'url': f.url,
      }, token: ativo?['token'] as String?);
    } catch (e) {
      throw const ErroApi('Não foi possível descarregar o ficheiro.');
    }
  }

  // ---------------- Notificações ----------------

  // As notificações já são só as do utilizador da sessão
  // Já filtradas pelas definições (Perfil › Notificações)
  Future<List<Notificacao>> notificacoes(String perfil) async {
    return PreferenciasNotificacoes.visiveis();
  }

  // Marca uma notificação como lida (no telemóvel e na API)
  Future<void> marcarComoLida(Notificacao n) async {
    n.lida = true;
    PreferenciasNotificacoes.atualizarNumero();
    await Basededados().alterarLocal(
      'notificacoes',
      {'lida': 1},
      'id_notificacao',
      n.id,
    );
    await Basededados().registarEnvio(
      rota: '/notificacoes/lidas',
      corpo: {
        'ids': [n.id],
      },
      descricao: 'Notificação lida',
    );
    Basededados().sincronizar();
  }

  Future<void> marcarTodasComoLidas(String perfil) async {
    for (final n in DadosLocais.notificacoes) {
      n.lida = true;
    }
    await Basededados().alterarLocal(
      'notificacoes',
      {'lida': 1},
      'id_notificacao',
      null,
    );
    await Basededados().registarEnvio(
      rota: '/notificacoes/lidas',
      corpo: {},
      descricao: 'Todas as notificações lidas',
    );
    Basededados().sincronizar();
  }

  // ---------------- Pedidos (administrador) ----------------

  // Pedidos por aceitar (só o administrador os vê na app)
  List<Encomenda> pedidosPorAceitar() {
    final lista = <Encomenda>[];
    for (final e in DadosLocais.encomendas) {
      if (e.estado == 'Em avaliação') lista.add(e);
    }
    return lista;
  }

  // "Coroa + Ponte" (tipos de trabalho de uma encomenda)
  String tiposDaEncomenda(String codigo) {
    final tipos = <String>[];
    for (final t in _trabalhosDe(codigo)) {
      tipos.add(t.tipo);
    }
    return tipos.isEmpty ? '-' : tipos.join(' + ');
  }

  // Aceitar um pedido com a data limite (POST /encomendas/:id/aceitar)
  Future<void> aceitarEncomenda(Encomenda e, DateTime dataLimite) async {
    if (e.id < 0) {
      throw const ErroApi('Esta encomenda ainda não foi enviada ao servidor.');
    }
    String dois(int n) => n.toString().padLeft(2, '0');
    final data =
        '${dataLimite.year}-${dois(dataLimite.month)}-${dois(dataLimite.day)}';
    final bd = Basededados();
    await bd.alterarLocal(
      'encomendas',
      {
        'estado': 'Por iniciar',
        'data_limite': data,
        'data_aceitacao': _agoraUtc(),
      },
      'id_encomenda',
      e.id,
    );
    for (final t in _trabalhosDe(e.codigo)) {
      await bd.alterarLocal(
        'trabalhos',
        {'estado': 'Por iniciar', 'data_limite': data},
        'id_encomenda_tipo',
        t.id,
      );
    }
    await _registarEEnviar(
      rota: '/encomendas/${e.id}/aceitar',
      corpo: {'data_limite': data},
      descricao: 'Pedido ${e.codigo} aceite',
    );
  }

  // ---------------- Palavra-passe ----------------
  // Estas operações precisam de rede: não passam pelo outbox, porque só a
  // API pode confirmar o código ou a password atual. Sem rede lançam a
  // exceção do http (o ecrã mostra "Sem ligação").

  // POST /recuperar-password/: a API envia um código de 6 dígitos por e-mail
  Future<String> pedirCodigoRecuperacao(String email) async {
    final r = await enviarPedido(null, '/recuperar-password/', {
      'email': email,
    });
    if (r.codigo != 200) throw ErroApi(r.mensagem);
    return '${r.dados['mensagem'] ?? 'Código enviado.'}';
  }

  // POST /recuperar-password/confirmar/: código + nova password
  Future<String> confirmarRecuperacao(
    String email,
    String codigo,
    String password,
  ) async {
    final r = await enviarPedido(null, '/recuperar-password/confirmar/', {
      'email': email,
      'codigo': codigo,
      'password': password,
    });
    if (r.codigo != 200) throw ErroApi(r.mensagem);
    await Basededados().atualizarPasswordLocal(email, password);
    return '${r.dados['mensagem'] ?? 'Palavra-passe alterada.'}';
  }

  // POST /alterar-password/: com sessão iniciada (Perfil)
  Future<String> alterarPassword(String atual, String nova) async {
    final utilizador = await Basededados().obterUtilizadorAtivo();
    if (utilizador == null) throw const ErroApi('Não há sessão ativa.');
    final r = await enviarPedido(
      utilizador['token'] as String?,
      '/alterar-password/',
      {'password_atual': atual, 'password_nova': nova},
    );
    if (r.codigo != 200) throw ErroApi(r.mensagem);
    await Basededados().atualizarPasswordLocal(
      utilizador['login'] as String,
      nova,
    );
    return '${r.dados['mensagem'] ?? 'Palavra-passe alterada.'}';
  }
}

// Resposta da API a um envio
class ResultadoEnvio {
  const ResultadoEnvio(this.codigo, this.dados, this.mensagem);

  final int codigo; // código HTTP
  final Map<String, dynamic> dados;
  final String mensagem; // mensagem de erro (se houver)
}

// Erro devolvido pela API (a mensagem já vem pronta para mostrar)
class ErroApi implements Exception {
  const ErroApi(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}
