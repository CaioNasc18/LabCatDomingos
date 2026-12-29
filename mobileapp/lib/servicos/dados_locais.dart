import 'dart:convert';

import '../modelos/encomenda.dart';
import '../modelos/ficheiro_trabalho.dart';
import '../modelos/nota.dart';
import '../modelos/notificacao.dart';
import 'preferencias_notificacoes.dart';
import '../modelos/trabalho.dart';
import 'basededados.dart';

/*
PESSOA 1 (Neru) — Dados em memória, lidos das tabelas locais (SQLite).

O /sync/ guarda o JSON da API nas tabelas locais (basededados.dart).
Aqui essas tabelas são convertidas nos modelos que os ecrãs usam
(Encomenda, Trabalho, Nota, Notificacao). Assim:
  - a app funciona sem rede, com os últimos dados sincronizados;
  - os ecrãs não precisam de saber de onde vêm os dados.

carregar() é chamado depois do login, ao abrir a app com sessão ativa
e depois de cada ação enviada à API.
*/

// Cores da escala VITA (botões da nova encomenda)
const coresVita = <String>['A1', 'A2', 'A3', 'A3.5', 'B1', 'B2', 'C1', 'D2'];

// Atalhos usados pelos ecrãs
String get clienteAtual => DadosLocais.nomeCliente;
String get colaboradorAtual => DadosLocais.nomeUtilizador;
List<String> get tiposTrabalho => DadosLocais.tiposTrabalho;
List<String> get colaboradores => DadosLocais.nomesColaboradores();

class DadosLocais {
  // Utilizador da sessão
  static String nomeUtilizador = '';
  static String email = '';
  static String perfil = '';
  static int? idCliente;
  static int? idColaborador;
  static int? idUtilizador;
  static String nomeCliente = '';
  static String nifCliente = '';
  static String moradaCliente = '';

  // Dados sincronizados
  static List<Encomenda> encomendas = [];
  static List<Trabalho> trabalhos = [];
  static List<Nota> notas = [];
  static List<Notificacao> notificacoes = [];
  static List<String> tiposTrabalho = [];
  static Map<String, int> idsTipos = {};
  static List<Map<String, Object?>> etapas = [];
  static List<Map<String, Object?>> listaColaboradores = [];
  // Clínicas (o administrador escolhe uma ao criar uma encomenda)
  static Map<String, int> clinicas = {};

  static bool get eCliente => perfil == 'cliente';
  static bool get eAdministrador => perfil == 'administrador';

  // ---------------- Leitura das tabelas ----------------

  static Future<void> carregar() async {
    final bd = Basededados();
    final dadosSaoDele = await _carregarUtilizador(bd);
    if (!dadosSaoDele) {
      // As tabelas locais são de outro utilizador (ou ainda não há /sync/)
      limpar(manterUtilizador: true);
      return;
    }

    final clientes = await bd.lerTabela('clientes');
    final linhasEncomendas = await bd.lerTabela('encomendas');
    final linhasTrabalhos = await bd.lerTabela('trabalhos');
    final pacientes = await bd.lerTabela('pacientes');
    final medicos = await bd.lerTabela('medicos');
    final dentes = await bd.lerTabela('trabalho_dentes');
    final tipos = await bd.lerTabela('tipos_trabalho');
    final execucoes = await bd.lerTabela('execucoes');
    final linhasNotas = await bd.lerTabela('notas');
    final ficheiros = await bd.lerTabela('ficheiros');
    final linhasNotificacoes = await bd.lerTabela('notificacoes');
    etapas = await bd.lerTabela('etapas');
    listaColaboradores = await bd.lerTabela('colaboradores');

    clinicas = {};
    for (final c in clientes) {
      clinicas[_texto(c['nome'])] = _inteiro(c['id_cliente']) ?? 0;
    }

    // Dados da clínica (o cliente só recebe a sua)
    if (eCliente) {
      for (final c in clientes) {
        if (_inteiro(c['id_cliente']) == idCliente) {
          nomeCliente = _texto(c['nome']);
          nifCliente = _texto(c['nif']);
          moradaCliente = _texto(c['morada']);
        }
      }
    }

    tiposTrabalho = [];
    idsTipos = {};
    for (final t in tipos) {
      tiposTrabalho.add(_texto(t['nome']));
      idsTipos[_texto(t['nome'])] = _inteiro(t['id_tipo_trabalho']) ?? 0;
    }

    // Trabalhos
    final novosTrabalhos = <Trabalho>[];
    for (final linha in linhasTrabalhos) {
      novosTrabalhos.add(_trabalho(linha, dentes, execucoes));
    }
    _substituirTrabalhos(novosTrabalhos);

    // Encomendas
    final novas = <Encomenda>[];
    for (final linha in linhasEncomendas) {
      novas.add(
        _encomenda(
          linha,
          clientes,
          pacientes,
          medicos,
          linhasTrabalhos,
          ficheiros,
        ),
      );
    }
    encomendas = novas;

    // Notas (mais recentes primeiro)
    final novasNotas = <Nota>[];
    for (final linha in linhasNotas.reversed) {
      final trabalho = _trabalhoPorId(_inteiro(linha['id_encomenda_tipo']));
      novasNotas.add(
        Nota(
          id: _inteiro(linha['id_nota']) ?? 0,
          // Notas ainda por enviar não têm id_utilizador: são deste telemóvel
          minha:
              linha['id_utilizador'] == null ||
              _inteiro(linha['id_utilizador']) == idUtilizador,
          idTrabalho: _inteiro(linha['id_encomenda_tipo']) ?? 0,
          codigoEncomenda: trabalho?.codigoEncomenda ?? '',
          trabalho: trabalho?.tipo ?? 'Encomenda',
          autor: _texto(linha['autor']),
          data: formatarDataHora(linha['data_criacao']),
          texto: _texto(linha['conteudo']),
          // O cliente só recebe as notas que pode ver
          visivelCliente: eCliente || linha['visibilidade'] == 'cliente',
        ),
      );
    }
    notas = novasNotas;

    // Notificações
    final novasNotificacoes = <Notificacao>[];
    for (final linha in linhasNotificacoes) {
      novasNotificacoes.add(_notificacao(linha));
    }
    notificacoes = novasNotificacoes;
    // Definições das notificações e número do badge
    await PreferenciasNotificacoes.ler();
  }

  // Devolve false se o último /sync/ guardado não for deste utilizador
  static Future<bool> _carregarUtilizador(Basededados bd) async {
    final ativo = await bd.obterUtilizadorAtivo();
    nomeUtilizador = _texto(ativo?['nome']);
    email = _texto(ativo?['login']);
    perfil = _texto(ativo?['perfil']);
    idCliente = _inteiro(ativo?['cliente_id']);
    idColaborador = null;
    idUtilizador = null;
    // O id de colaborador vem na secção "eu" do último /sync/
    final corpo = await bd.obterResposta('/sync/');
    if (corpo == null) return false;
    try {
      final eu = (jsonDecode(corpo) as Map<String, dynamic>)['eu'];
      if (eu is! Map) return false;
      if ('${eu['email']}'.toLowerCase() != email.toLowerCase()) return false;
      idColaborador = _inteiro(eu['colaborador_id']);
      idUtilizador = _inteiro(eu['id_utilizador']);
      if (eu['nome'] != null) nomeUtilizador = _texto(eu['nome']);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Mantém os mesmos objetos Trabalho (os ecrãs abertos guardam-nos)
  static void _substituirTrabalhos(List<Trabalho> novos) {
    final resultado = <Trabalho>[];
    for (final novo in novos) {
      final antigo = _trabalhoPorId(novo.id);
      if (antigo != null) {
        antigo.atualizarCom(novo);
        resultado.add(antigo);
      } else {
        resultado.add(novo);
      }
    }
    trabalhos = resultado;
  }

  static Trabalho? _trabalhoPorId(int? id) {
    for (final t in trabalhos) {
      if (t.id == id) return t;
    }
    return null;
  }

  static Trabalho _trabalho(
    Map<String, Object?> linha,
    List<Map<String, Object?>> dentes,
    List<Map<String, Object?>> execucoes,
  ) {
    final id = _inteiro(linha['id_encomenda_tipo']) ?? 0;
    final estadoApi = _texto(linha['estado']);

    final listaDentes = <String>[];
    for (final d in dentes) {
      if (_inteiro(d['id_encomenda_tipo']) == id) {
        listaDentes.add(_texto(d['numero_dente']));
      }
    }

    // Execuções deste trabalho (só o colaborador as recebe)
    Map<String, Object?>? emCurso;
    Map<String, Object?>? ultimaConcluida;
    final concluidas = <EtapaConcluida>[];
    for (final x in execucoes) {
      if (_inteiro(x['id_encomenda_tipo']) != id) continue;
      if (x['data_fim'] == null) {
        emCurso = x;
      } else {
        ultimaConcluida = x;
        concluidas.add(
          EtapaConcluida(
            etapa: _texto(x['etapa']),
            data: formatarData(x['data_fim']).substring(0, 5),
            colaborador: _texto(x['colaborador']),
            inicio: formatarDataHora(x['data_inicio']),
            fim: formatarDataHora(x['data_fim']),
            duracao: _duracao(x['data_inicio'], x['data_fim']),
            observacoes: x['observacoes'] == null
                ? ''
                : _texto(x['observacoes']),
          ),
        );
      }
    }

    var estado = EstadoTrabalho.disponivel;
    var etapa = '';
    String? responsavel;
    var inicio = '';
    if (estadoApi == 'Em avaliação') {
      estado = EstadoTrabalho.avaliacao;
    } else if (estadoApi == 'Em espera') {
      estado = EstadoTrabalho.espera;
    } else if (emCurso != null) {
      // Inclui a faturação e o envio final de um trabalho já concluído
      estado = EstadoTrabalho.execucao;
    } else if (estadoApi == 'Concluído' || estadoApi == 'Entregue') {
      estado = EstadoTrabalho.concluido;
    }

    if (emCurso != null) {
      etapa = _texto(emCurso['etapa']);
      responsavel = _texto(emCurso['colaborador']);
      inicio = formatarDataHora(emCurso['data_inicio']);
    } else if (ultimaConcluida != null &&
        ultimaConcluida['id_colaborador_seguinte'] != null &&
        estado == EstadoTrabalho.disponivel) {
      // Encaminhado: fica reservado para o colaborador seguinte
      responsavel = _nomeColaborador(
        _inteiro(ultimaConcluida['id_colaborador_seguinte']),
      );
      etapa = _nomeEtapa(_inteiro(ultimaConcluida['id_etapa_seguinte']));
    } else if (estado == EstadoTrabalho.espera && ultimaConcluida != null) {
      responsavel = _texto(ultimaConcluida['colaborador']);
    }

    return Trabalho(
      id: id,
      codigoEncomenda: _texto(linha['codigo']),
      tipo: _texto(linha['tipo_trabalho']),
      natureza: _texto(linha['natureza'], '-'),
      dentes: listaDentes.isEmpty ? '-' : listaDentes.join(', '),
      etapa: etapa,
      estado: estado,
      responsavel: responsavel,
      inicio: inicio,
      motivoEspera: _texto(linha['motivo_espera']),
      idTipo: _inteiro(linha['id_tipo_trabalho']) ?? 0,
      idExecucao: emCurso == null ? null : _inteiro(emCurso['id_execucao']),
      estadoApi: estadoApi,
      estadoCliente: eCliente
          ? _comoCliente(estadoApi)
          : estadoParaCliente(estadoApi),
      concluidas: concluidas,
    );
  }

  static Encomenda _encomenda(
    Map<String, Object?> linha,
    List<Map<String, Object?>> clientes,
    List<Map<String, Object?>> pacientes,
    List<Map<String, Object?>> medicos,
    List<Map<String, Object?>> linhasTrabalhos,
    List<Map<String, Object?>> ficheiros,
  ) {
    final idEncomenda = _inteiro(linha['id_encomenda']);

    var clinica = '';
    for (final c in clientes) {
      if (_inteiro(c['id_cliente']) == _inteiro(linha['id_cliente'])) {
        clinica = _texto(c['nome']);
      }
    }
    var paciente = '-';
    var idade = 0;
    for (final p in pacientes) {
      if (_inteiro(p['id_paciente']) == _inteiro(linha['id_paciente'])) {
        paciente = _texto(p['nome'], '-');
        idade = _inteiro(p['idade']) ?? 0;
      }
    }
    var medico = '-';
    for (final m in medicos) {
      if (_inteiro(m['id_medico']) == _inteiro(linha['id_medico'])) {
        medico = _texto(m['cedula_profissional'], '-');
      }
    }

    // Cor e consulta estão em cada trabalho; usa-se o primeiro que as tiver
    var cor = '-';
    var consulta = '-';
    final idsTrabalhos = <int>[];
    for (final t in linhasTrabalhos) {
      if (_inteiro(t['id_encomenda']) != idEncomenda) continue;
      idsTrabalhos.add(_inteiro(t['id_encomenda_tipo']) ?? 0);
      if (cor == '-' && t['cor'] != null) cor = _texto(t['cor']);
      if (consulta == '-' && t['data_prevista_consulta'] != null) {
        consulta = formatarData(t['data_prevista_consulta']);
      }
    }
    final listaFicheiros = <FicheiroTrabalho>[];
    for (final f in ficheiros) {
      if (idsTrabalhos.contains(_inteiro(f['id_encomenda_tipo']))) {
        listaFicheiros.add(ficheiroDe(f));
      }
    }

    return Encomenda(
      id: idEncomenda ?? 0,
      codigo: _texto(linha['codigo']),
      clinica: clinica,
      medico: medico,
      paciente: paciente,
      idadePaciente: idade,
      cor: cor,
      dataCriacao: formatarData(linha['data_criacao']),
      proximaConsulta: consulta,
      prazo: linha['data_limite'] == null
          ? 'A definir'
          : formatarData(linha['data_limite']),
      estado: eCliente
          ? _comoCliente(_texto(linha['estado']))
          : _texto(linha['estado']),
      notaExtra: _texto(linha['observacoes']),
      ficheiros: listaFicheiros,
      aceite: linha['data_limite'] != null,
    );
  }

  // Linha da tabela "ficheiros" -> FicheiroTrabalho
  static FicheiroTrabalho ficheiroDe(Map<String, Object?> f) {
    final nome = _texto(f['nome'], _texto(f['ficheiro_path']).split('/').last);
    final url = f['url'];
    return FicheiroTrabalho(
      id: _inteiro(f['id']) ?? 0,
      idTrabalho: _inteiro(f['id_encomenda_tipo']) ?? 0,
      nome: nome,
      tipo: _texto(f['tipo_ficheiro'], tipoDoFicheiro(nome)),
      visivelCliente: f['visibilidade'] == 'cliente',
      data: formatarDataHora(f['data_upload']),
      url: url == null ? null : '$url',
      caminhoLocal: f['caminho_local'] == null ? null : '${f['caminho_local']}',
      pendente: f['origem'] == 'pendente',
    );
  }

  static Notificacao _notificacao(Map<String, Object?> linha) {
    final mensagem = _texto(linha['mensagem']);
    final codigo =
        RegExp(r'ENC-\d{4}-\d+').firstMatch(mensagem)?.group(0) ?? '';
    final data = _data(linha['data_criacao'], utc: true);
    return Notificacao(
      id: _inteiro(linha['id_notificacao']) ?? 0,
      titulo: _tituloNotificacao(_texto(linha['tipo'])),
      texto: mensagem,
      detalhe: codigo.isEmpty
          ? _tempoPassado(data)
          : '$codigo · ${_tempoPassado(data)}',
      codigoEncomenda: codigo,
      lida: linha['lida'] == 1 || linha['lida'] == true,
      grupo: _grupoDia(data),
      tipo: _texto(linha['tipo']),
      data: data,
    );
  }

  static String _tituloNotificacao(String tipo) {
    switch (tipo) {
      case 'nota':
        return 'Nova nota adicionada';
      case 'estado_trabalho':
        return 'Atualização do trabalho';
      case 'encaminhamento':
        return 'Trabalho encaminhado';
      case 'novo_pedido':
        return 'Novo pedido';
      default:
        return 'Notificação';
    }
  }

  // ---------------- Consultas para os ecrãs ----------------

  static List<String> nomesColaboradores() {
    final nomes = <String>[];
    for (final c in listaColaboradores) {
      if (_inteiro(c['id_colaborador']) != idColaborador) {
        nomes.add(_texto(c['nome']));
      }
    }
    return nomes;
  }

  static int? idDoColaborador(String nome) {
    for (final c in listaColaboradores) {
      if (_texto(c['nome']) == nome) return _inteiro(c['id_colaborador']);
    }
    return null;
  }

  static String _nomeColaborador(int? id) {
    for (final c in listaColaboradores) {
      if (_inteiro(c['id_colaborador']) == id) return _texto(c['nome']);
    }
    return '';
  }

  // Etapas do processo de um tipo de trabalho (pela ordem do processo)
  static List<Map<String, Object?>> etapasDoTipo(int idTipo) {
    final lista = <Map<String, Object?>>[];
    for (final e in etapas) {
      if (_inteiro(e['id_tipo_trabalho']) == idTipo) lista.add(e);
    }
    return lista;
  }

  static int? idDaEtapa(int idTipo, String nome) {
    for (final e in etapasDoTipo(idTipo)) {
      if (_texto(e['nome']) == nome) return _inteiro(e['id_etapa']);
    }
    return null;
  }

  static String _nomeEtapa(int? id) {
    for (final e in etapas) {
      if (_inteiro(e['id_etapa']) == id) return _texto(e['nome']);
    }
    return '';
  }

  // Estado que o cliente vê (igual à função fn_estado_cliente da BD)
  static String estadoParaCliente(String estado) {
    switch (estado) {
      case 'Em avaliação':
        return 'Por aprovar';
      case 'Em espera':
        return 'Em espera';
      case 'Concluído':
      case 'Entregue':
        return 'Concluído';
      default:
        return 'Em processamento';
    }
  }

  // O cliente recebe o estado já simplificado pela BD (fn_estado_cliente).
  // Um pedido ainda não aceite aparece na app como "Por aprovar", mesmo que
  // a BD ainda devolva o nome antigo ("Por iniciar").
  static String _comoCliente(String estado) =>
      estado == 'Por iniciar' ? 'Por aprovar' : estado;

  // ---------------- Conversões ----------------

  static String _texto(Object? valor, [String seNulo = '']) =>
      valor == null ? seNulo : '$valor';

  static int? _inteiro(Object? valor) {
    if (valor == null) return null;
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return int.tryParse('$valor');
  }

  // '2026-11-28 11:02:38.7' -> DateTime.
  // As horas da BD estão em UTC; com utc = true passam para a hora local.
  static DateTime? _data(Object? valor, {bool utc = false}) {
    if (valor == null) return null;
    final texto = '$valor'.replaceFirst(' ', 'T');
    if (utc && texto.contains('T')) {
      return DateTime.tryParse('${texto}Z')?.toLocal();
    }
    return DateTime.tryParse(texto);
  }

  static String _doisDigitos(int n) => n < 10 ? '0$n' : '$n';

  static String formatarData(Object? valor) {
    final d = _data(valor);
    if (d == null) return '-';
    return '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year}';
  }

  // Tempo entre o início e o fim de uma etapa (ex.: '2 h 15 min', '3 dias')
  static String _duracao(Object? inicio, Object? fim) {
    final a = _data(inicio, utc: true);
    final b = _data(fim, utc: true);
    if (a == null || b == null) return '';
    final minutos = b.difference(a).inMinutes;
    if (minutos < 1) return 'menos de 1 min';
    if (minutos < 60) return '$minutos min';
    if (minutos < 24 * 60) {
      final m = minutos % 60;
      return m == 0 ? '${minutos ~/ 60} h' : '${minutos ~/ 60} h $m min';
    }
    final dias = minutos ~/ (24 * 60);
    return dias == 1 ? '1 dia' : '$dias dias';
  }

  static String formatarDataHora(Object? valor) {
    final d = _data(valor, utc: true);
    if (d == null) return '-';
    return '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year} '
        '${_doisDigitos(d.hour)}:${_doisDigitos(d.minute)}';
  }

  static String _grupoDia(DateTime? d) {
    if (d == null) return 'Anteriores';
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final dia = DateTime(d.year, d.month, d.day);
    final dias = hoje.difference(dia).inDays;
    if (dias <= 0) return 'Hoje';
    if (dias == 1) return 'Ontem';
    return '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year}';
  }

  static String _tempoPassado(DateTime? d) {
    if (d == null) return '';
    final diferenca = DateTime.now().difference(d);
    if (diferenca.inMinutes < 1) return 'Agora';
    if (diferenca.inMinutes < 60) return 'Há ${diferenca.inMinutes} min';
    if (diferenca.inHours < 24) return 'Há ${diferenca.inHours} h';
    if (diferenca.inDays == 1) return 'Há 1 dia';
    return 'Há ${diferenca.inDays} dias';
  }

  // Limpa tudo (ao terminar a sessão)
  static void limpar({bool manterUtilizador = false}) {
    if (!manterUtilizador) {
      nomeUtilizador = '';
      email = '';
      perfil = '';
      idCliente = null;
      idColaborador = null;
    }
    nomeCliente = '';
    nifCliente = '';
    moradaCliente = '';
    encomendas = [];
    trabalhos = [];
    notas = [];
    notificacoes = [];
  }
}
