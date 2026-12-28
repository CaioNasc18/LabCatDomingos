/*
PESSOA 1 (Neru) — Ficheiro de um trabalho (scan STL, fotografia, PDF, ...).
Os metadados vêm da tabela local "ficheiros" (preenchida pelo /sync/);
o conteúdo só é descarregado quando o utilizador o abre (Aula 11).
*/
class FicheiroTrabalho {
  const FicheiroTrabalho({
    required this.id,
    required this.idTrabalho,
    required this.nome,
    required this.tipo,
    required this.visivelCliente,
    required this.data,
    this.url,
    this.caminhoLocal,
    this.pendente = false,
  });

  final int id; // id na tabela ficheiros (negativo enquanto não foi enviado)
  final int idTrabalho;
  final String nome;
  final String tipo; // stl, imagem, pdf ou outro
  final bool visivelCliente;
  final String data;
  final String? url; // onde a API serve o conteúdo
  final String? caminhoLocal; // cópia no telemóvel (ficheiros por enviar)
  final bool pendente; // ainda não chegou à API

  // Nome no disco: usa o id para não haver repetidos entre trabalhos
  String get nomeLocal => '${id}_$nome';
}

// Tipo (enum da API) a partir da extensão do ficheiro
String tipoDoFicheiro(String nome) {
  final extensao = nome.contains('.') ? nome.split('.').last.toLowerCase() : '';
  if (extensao == 'stl') return 'stl';
  if (extensao == 'pdf') return 'pdf';
  if (['jpg', 'jpeg', 'png', 'heic', 'webp', 'gif'].contains(extensao)) {
    return 'imagem';
  }
  return 'outro';
}
