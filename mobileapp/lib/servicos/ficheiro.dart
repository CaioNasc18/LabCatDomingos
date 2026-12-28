import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/*
PESSOA 1 (Neru) — Classe Ficheiro (Aula 11).
Tal como Servidor agrupa o HTTP e Basededados agrupa o SQLite, esta classe
agrupa tudo o que mexe com ficheiros no disco:
  guardar, ler, descarregarDoTrabalho e enviar.
O nome local usa sempre o id do registo da tabela "ficheiros".

escolher() usa o pacote file_picker para o utilizador escolher um ficheiro
do telemóvel.
fotografar() usa o image_picker (Aula 12): câmara ou galeria.
*/
class Ficheiro {
  const Ficheiro();

  // Grava bytes na pasta temporária (cache) ou na persistente da app
  Future<File> guardar(
    List<int> dados,
    String nome, {
    bool persistente = false,
  }) async {
    final dir = persistente
        ? await getApplicationDocumentsDirectory()
        : await getTemporaryDirectory();
    final ficheiro = File('${dir.path}/$nome');
    return ficheiro.writeAsBytes(dados);
  }

  // Lê um ficheiro guardado (null se não existir)
  Future<List<int>?> ler(String nome, {bool persistente = false}) async {
    final dir = persistente
        ? await getApplicationDocumentsDirectory()
        : await getTemporaryDirectory();
    final ficheiro = File('${dir.path}/$nome');
    if (!await ficheiro.exists()) return null;
    return ficheiro.readAsBytes();
  }

  // Caminho de um ficheiro já guardado na pasta persistente (ou null)
  Future<File?> local(String nome) async {
    final dir = await getApplicationDocumentsDirectory();
    final ficheiro = File('${dir.path}/$nome');
    return await ficheiro.exists() ? ficheiro : null;
  }

  // Descarrega o ficheiro de um trabalho (linha da tabela "ficheiros").
  // O url é uma rota da nossa API, por isso leva o token no cabeçalho.
  Future<File> descarregarDoTrabalho(
    Map<String, dynamic> dados, {
    String? token,
  }) async {
    final resposta = await http.get(
      Uri.parse(dados['url'] as String),
      headers: token == null ? {} : {'Authorization': 'Bearer $token'},
    );
    if (resposta.statusCode != 200) {
      throw Exception('Erro ao descarregar ficheiro.');
    }
    final nomeLocal = '${dados['id']}_${dados['nome']}';
    return guardar(resposta.bodyBytes, nomeLocal, persistente: true);
  }

  // Envia um ficheiro local para a API (multipart/form-data).
  // Devolve true se a API o aceitou (201). Sem rede, lança exceção.
  Future<bool> enviar(
    String url,
    String token,
    File local, {
    required int trabalhoId,
    required String nome,
    required String tipo,
    required String visibilidade,
  }) async {
    final pedido = http.MultipartRequest('POST', Uri.parse(url))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['trabalho_id'] = '$trabalhoId'
      ..fields['nome'] = nome
      ..fields['tipo'] = tipo
      ..fields['visibilidade'] = visibilidade
      ..files.add(await http.MultipartFile.fromPath('ficheiro', local.path));
    final resposta = await pedido.send();
    return resposta.statusCode == 201;
  }

  // O utilizador escolhe um ficheiro; é logo copiado para a pasta
  // persistente da app (gravar localmente primeiro, como no outbox).
  // Devolve o ficheiro copiado, ou null se cancelar.
  Future<File?> escolher() async {
    final escolhido = await FilePicker.pickFile();
    if (escolhido == null) return null;
    final bytes = await escolhido.readAsBytes();
    final nome = '${DateTime.now().millisecondsSinceEpoch}_${escolhido.name}';
    return guardar(bytes, 'por_enviar_$nome', persistente: true);
  }

  // Aula 12: tira uma foto (câmara) ou escolhe uma da galeria e copia-a
  // para a pasta persistente, como o escolher(). Devolve null se cancelar
  // ou se a permissão da câmara for recusada.
  Future<File?> fotografar(ImageSource origem) async {
    final foto = await ImagePicker().pickImage(
      source: origem,
      imageQuality: 85,
    );
    if (foto == null) return null;
    final bytes = await foto.readAsBytes();
    final agora = DateTime.now().millisecondsSinceEpoch;
    return guardar(
      bytes,
      'por_enviar_${agora}_foto_$agora.jpg',
      persistente: true,
    );
  }
}

// Nome original de um ficheiro copiado por escolher()
String nomeOriginal(File ficheiro) {
  final nome = ficheiro.path.split('/').last;
  final partes = nome.split('_');
  // por_enviar_<tempo>_<nome original>
  if (nome.startsWith('por_enviar_') && partes.length > 3) {
    return partes.sublist(3).join('_');
  }
  return nome;
}
