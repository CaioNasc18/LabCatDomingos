/*
PESSOA 1 (Neru) — Notificação apresentada a um utilizador (cliente ou colaborador).
*/
class Notificacao {
  Notificacao({
    required this.titulo,
    required this.texto,
    required this.detalhe,
    required this.codigoEncomenda,
    this.lida = false,
    this.grupo = 'Hoje',
    this.id = 0,
    this.tipo = '',
    this.data,
  });

  final int id; // id_notificacao
  final String tipo; // nota, estado_trabalho, encaminhamento, novo_pedido
  final DateTime? data; // quando foi criada
  final String titulo;
  final String texto;
  final String detalhe; // ex.: 'OT-2026-0047 · João Silva · Há 10 minutos'
  final String codigoEncomenda;
  bool lida;
  final String grupo; // 'Hoje', 'Ontem' ou uma data (secções da lista)
}
