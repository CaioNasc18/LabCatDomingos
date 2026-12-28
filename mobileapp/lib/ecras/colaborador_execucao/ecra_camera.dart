import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/basededados.dart';
import '../../servicos/ficheiro.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 5 (Robin) — EcraCamera (Aula 12), sub-rota /colaborador/camera.
O colaborador escolhe o trabalho, tira a fotografia (ou escolhe da galeria)
e guarda-a no telemóvel, na fila fotos_pendentes.
Este ecrã nunca contacta o servidor: o envio é feito pelo EcraColaborador,
em cada sincronização. Em baixo mostra-se a fila do que ainda não foi
confirmado pelo servidor.
*/
class EcraCamera extends StatefulWidget {
  const EcraCamera({super.key, this.trabalhoId});

  // Trabalho já escolhido (quando se abre a partir de Executar trabalho)
  final int? trabalhoId;

  @override
  State<EcraCamera> createState() => _EcraCameraState();
}

class _EcraCameraState extends State<EcraCamera> {
  final _servidor = const Servidor(url: urlApi);
  final _basededados = Basededados();
  late Future<List<Trabalho>> _futuroTrabalhos;
  late Future<List<Map<String, Object?>>> _futuroFila;
  int? _trabalhoId;
  bool _visivelCliente = false;
  // Bytes da fotografia tirada (ainda não guardada)
  List<int>? _fotoCapturada;
  bool _aGuardar = false;

  @override
  void initState() {
    super.initState();
    _trabalhoId = widget.trabalhoId;
    _futuroTrabalhos = _servidor.meusTrabalhos();
    _futuroFila = _basededados.obterFotosPendentes();
  }

  // Câmara ou galeria: a mesma chamada, só muda a origem
  Future<void> _tirarFoto(ImageSource origem) async {
    final foto = await ImagePicker().pickImage(
      source: origem,
      imageQuality: 85,
    );
    if (foto == null) return; // cancelou ou recusou a permissão
    final bytes = await foto.readAsBytes();
    setState(() {
      _fotoCapturada = bytes;
    });
  }

  Future<void> _guardar() async {
    final bytes = _fotoCapturada;
    final trabalhoId = _trabalhoId;
    if (bytes == null || trabalhoId == null) return;
    setState(() {
      _aGuardar = true;
    });
    // A foto é nova (sem id do servidor): o nome usa a data/hora em ms
    final nome = 'foto_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ficheiroLocal = await const Ficheiro().guardar(
      bytes,
      nome,
      persistente: true,
    );
    await _basededados.guardarFotoPendente(
      trabalhoId: trabalhoId,
      caminhoLocal: ficheiroLocal.path,
      tipo: 'imagem',
      visibilidade: _visivelCliente ? 'cliente' : 'interna',
    );
    if (!mounted) return;
    setState(() {
      _aGuardar = false;
      _fotoCapturada = null;
      _futuroFila = _basededados.obterFotosPendentes();
    });
    mostrarMensagem(
      context,
      'Fotografia guardada. É enviada na próxima sincronização.',
    );
  }

  void _escolherTrabalho(int id) {
    setState(() {
      _trabalhoId = id;
    });
  }

  void _escolherVisibilidade(bool visivel) {
    setState(() {
      _visivelCliente = visivel;
    });
  }

  // Trabalhos do colaborador (para o nome na fila)
  List<Trabalho> _trabalhos = [];

  String _nomeTrabalho(int? id) {
    for (final t in _trabalhos) {
      if (t.id == id) return '${t.codigoEncomenda} · ${t.tipo}';
    }
    return 'Trabalho $id';
  }

  Widget _escolhaTrabalho() {
    return FutureBuilder<List<Trabalho>>(
      future: _futuroTrabalhos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AguardaDados();
        }
        final trabalhos = snapshot.data ?? [];
        _trabalhos = trabalhos;
        if (trabalhos.isEmpty) {
          return const TextoSecundario(
            texto: 'Não tem trabalhos atribuídos para fotografar.',
          );
        }
        return Column(
          children: [
            for (final t in trabalhos)
              OpcaoLista(
                texto: '${t.codigoEncomenda} · ${t.tipo}',
                selecionada: _trabalhoId == t.id,
                aoTocar: () => _escolherTrabalho(t.id),
              ),
          ],
        );
      },
    );
  }

  Widget _fila() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: _futuroFila,
      builder: (context, snapshot) {
        final fila = snapshot.data ?? [];
        if (fila.isEmpty) {
          return const TextoSecundario(texto: 'Nada por enviar.');
        }
        return Column(
          children: [
            for (final foto in fila)
              ListTile(
                leading: SizedBox(
                  width: 48,
                  height: 48,
                  child: Image.file(
                    File(foto['caminho_local'] as String),
                    fit: BoxFit.cover,
                  ),
                ),
                title: Text(_nomeTrabalho(foto['trabalho_id'] as int?)),
                subtitle: Text(
                  foto['visibilidade'] == 'cliente'
                      ? 'Por enviar · visível para o cliente'
                      : 'Por enviar · interna',
                ),
                trailing: Icon(
                  Icons.cloud_upload_outlined,
                  color: CoresLab.secundario,
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final foto = _fotoCapturada;
    return Scaffold(
      appBar: const MinhaAppBar(
        titulo: 'Fotografar trabalho',
        subtitulo: 'Câmara',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const TituloSeccao(texto: 'Trabalho'),
          _escolhaTrabalho(),
          const TituloSeccao(texto: 'Fotografia'),
          if (foto != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(CantosLab.cartao),
              child: Image.memory(
                Uint8List.fromList(foto),
                height: 260,
                fit: BoxFit.cover,
              ),
            ),
          if (foto != null) const SizedBox(height: 12),
          Row(
            children: [
              BotaoEscolha(
                texto: 'Câmara',
                selecionado: false,
                aoPressionar: () => _tirarFoto(ImageSource.camera),
              ),
              BotaoEscolha(
                texto: 'Galeria',
                selecionado: false,
                aoPressionar: () => _tirarFoto(ImageSource.gallery),
              ),
            ],
          ),
          const TituloSeccao(texto: 'Visibilidade'),
          Row(
            children: [
              BotaoEscolha(
                texto: 'Interna',
                selecionado: !_visivelCliente,
                aoPressionar: () => _escolherVisibilidade(false),
              ),
              BotaoEscolha(
                texto: 'Visível para o cliente',
                selecionado: _visivelCliente,
                aoPressionar: () => _escolherVisibilidade(true),
              ),
            ],
          ),
          const SizedBox(height: 20),
          BotaoPrincipal(
            texto: _aGuardar ? 'A guardar...' : 'Guardar fotografia',
            aoPressionar: foto == null || _trabalhoId == null || _aGuardar
                ? null
                : _guardar,
          ),
          const TituloSeccao(texto: 'Por enviar'),
          _fila(),
        ],
      ),
    );
  }
}
