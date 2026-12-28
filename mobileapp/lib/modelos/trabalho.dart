/*
PESSOA 1 (Neru) — Trabalho de uma encomenda (ex.: Coroa Zr.).
O colaborador vê a etapa; o cliente só vê o estado.
*/

// Estados internos de um trabalho
class EstadoTrabalho {
  static const String disponivel = 'disponivel';
  static const String execucao = 'execucao';
  static const String espera = 'espera';
  static const String concluido = 'concluido';
  static const String avaliacao = 'avaliacao'; // encomenda ainda não aceite
}

// Registo de uma etapa já concluída
class EtapaConcluida {
  EtapaConcluida({
    required this.etapa,
    required this.data,
    required this.colaborador,
    this.inicio = '-',
    this.fim = '-',
    this.duracao = '',
    this.observacoes = '',
  });

  final String etapa;
  final String data; // dd/mm (fim), para listas curtas
  final String colaborador;
  final String inicio; // dd/mm/aaaa hh:mm
  final String fim; // dd/mm/aaaa hh:mm
  final String duracao; // ex.: '2 h 15 min'
  final String observacoes; // escritas ao finalizar a etapa
}

class Trabalho {
  Trabalho({
    required this.id,
    required this.codigoEncomenda,
    required this.tipo,
    required this.natureza,
    required this.dentes,
    required this.etapa,
    required this.estado,
    this.responsavel,
    this.inicio = '',
    this.motivoEspera = '',
    this.idTipo = 0,
    this.idExecucao,
    this.estadoApi = '',
    this.estadoCliente = '',
    List<EtapaConcluida>? concluidas,
  }) : concluidas = concluidas ?? [];

  final int id; // id_encomenda_tipo na base de dados
  final String codigoEncomenda;
  final String tipo;
  String natureza; // Físico ou Digital
  String dentes;
  int idTipo; // id_tipo_trabalho (para saber as etapas)
  int? idExecucao; // etapa em curso (null = nenhuma)
  String estadoApi; // estado tal como está na BD
  String estadoCliente; // Por iniciar, Em processamento, Em espera, Concluído

  String etapa; // etapa atual ou etapa disponível
  String estado; // ver EstadoTrabalho
  String? responsavel; // null = disponível para qualquer colaborador
  String inicio;
  String motivoEspera;
  final List<EtapaConcluida> concluidas;

  // Copia os dados de uma versão mais recente do mesmo trabalho
  // (depois de um /sync/), para os ecrãs abertos verem as alterações.
  void atualizarCom(Trabalho novo) {
    natureza = novo.natureza;
    dentes = novo.dentes;
    etapa = novo.etapa;
    estado = novo.estado;
    responsavel = novo.responsavel;
    inicio = novo.inicio;
    motivoEspera = novo.motivoEspera;
    idTipo = novo.idTipo;
    idExecucao = novo.idExecucao;
    estadoApi = novo.estadoApi;
    estadoCliente = novo.estadoCliente;
    concluidas
      ..clear()
      ..addAll(novo.concluidas);
  }
}

// Texto curto dos dentes de um trabalho, para não ocupar o ecrã todo:
//   - arcada completa → "Arcada superior" / "Arcada inferior" / "Ambas as arcadas";
//   - dentes seguidos do mesmo quadrante → intervalo ("11–14");
//   - os restantes, separados por vírgulas ("11–13, 21, 36–38").
// Os dados não mudam: na API continuam a ir os dentes um a um.
String resumoDentes(String dentes) {
  final numeros = <int>{};
  for (final parte in dentes.split(',')) {
    final n = int.tryParse(parte.trim());
    if (n != null) numeros.add(n);
  }
  if (numeros.isEmpty) return '-';

  List<int> arcada(int q1, int q2) => [
    for (var i = 1; i <= 8; i++) q1 * 10 + i,
    for (var i = 1; i <= 8; i++) q2 * 10 + i,
  ];
  final partes = <String>[];
  final superior = arcada(1, 2);
  final inferior = arcada(4, 3);
  final temSuperior = numeros.containsAll(superior);
  final temInferior = numeros.containsAll(inferior);
  if (temSuperior && temInferior) {
    partes.add('Ambas as arcadas');
  } else if (temSuperior) {
    partes.add('Arcada superior');
  } else if (temInferior) {
    partes.add('Arcada inferior');
  }
  if (temSuperior) numeros.removeAll(superior);
  if (temInferior) numeros.removeAll(inferior);

  // Intervalos dentro de cada quadrante (11 e 21 não são "seguidos")
  final ordenados = numeros.toList()..sort();
  var i = 0;
  while (i < ordenados.length) {
    var fim = i;
    while (fim + 1 < ordenados.length &&
        ordenados[fim + 1] == ordenados[fim] + 1 &&
        ordenados[fim + 1] ~/ 10 == ordenados[i] ~/ 10) {
      fim++;
    }
    partes.add(
      fim - i >= 2
          ? '${ordenados[i]}–${ordenados[fim]}'
          : [for (var k = i; k <= fim; k++) '${ordenados[k]}'].join(', '),
    );
    i = fim + 1;
  }
  return partes.join(', ');
}
