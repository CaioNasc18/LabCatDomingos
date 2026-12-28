/*
PESSOA 1 (Neru) — Nota escrita num trabalho da encomenda (pelo laboratório ou pela clínica).
Só as notas com visivelCliente = true aparecem ao cliente.
minha = escrita pelo utilizador da sessão (no cliente mostra o nome da clínica).
*/
class Nota {
  Nota({
    required this.codigoEncomenda,
    required this.trabalho,
    required this.autor,
    required this.data,
    required this.texto,
    required this.visivelCliente,
    this.ficheiro = '',
    this.idTrabalho = 0,
    this.id = 0,
    this.minha = false,
  });

  final int id; // id_nota (negativo enquanto não for enviada à API)
  final int idTrabalho; // id_encomenda_tipo
  final String codigoEncomenda;
  final String trabalho; // tipo de trabalho ou 'Encomenda'
  final String autor;
  final String data;
  final String texto;
  final bool visivelCliente;
  final String ficheiro;
  final bool minha;

  bool get porEnviar => id < 0;
}
