import 'dart:io';

import 'package:flutter/material.dart';

import '../../modelos/ficheiro_trabalho.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 1 (Neru) — Ficheiros dos trabalhos (Aula 11), usado pelos dois perfis.
Tocar num ficheiro: se já está no telemóvel abre-o; senão descarrega-o da
API (Ficheiro.descarregarDoTrabalho) e guarda-o na pasta persistente.
As imagens abrem dentro da app; os outros tipos (STL, PDF) ficam guardados
no telemóvel.
*/

IconData iconeDoTipo(String tipo) {
  switch (tipo) {
    case 'imagem':
      return Icons.image_outlined;
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'stl':
      return Icons.view_in_ar_outlined;
    default:
      return Icons.insert_drive_file_outlined;
  }
}

// Uma linha da lista de ficheiros
class OpcaoFicheiro extends StatefulWidget {
  const OpcaoFicheiro({
    super.key,
    required this.ficheiro,
    this.mostrarVisibilidade = false,
  });

  final FicheiroTrabalho ficheiro;
  final bool mostrarVisibilidade; // só o colaborador vê "Interno"

  @override
  State<OpcaoFicheiro> createState() => _OpcaoFicheiroState();
}

class _OpcaoFicheiroState extends State<OpcaoFicheiro> {
  final _servidor = const Servidor(url: urlApi);
  bool _aAbrir = false;

  Future<void> _abrir() async {
    setState(() {
      _aAbrir = true;
    });
    final File local;
    try {
      local = await _servidor.abrirFicheiro(widget.ficheiro);
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _aAbrir = false;
      });
      mostrarMensagem(context, e.mensagem);
      return;
    }
    if (!mounted) return;
    setState(() {
      _aAbrir = false;
    });
    if (widget.ficheiro.tipo == 'imagem') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              VerImagem(nome: widget.ficheiro.nome, ficheiro: local),
        ),
      );
    } else {
      mostrarMensagem(
        context,
        'Guardado no telemóvel: ${widget.ficheiro.nome}',
      );
    }
  }

  String _subtitulo() {
    final f = widget.ficheiro;
    if (f.pendente) return 'A enviar…';
    final partes = <String>[f.data];
    if (widget.mostrarVisibilidade) {
      partes.add(f.visivelCliente ? 'Visível para o cliente' : 'Interno');
    }
    return partes.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(iconeDoTipo(widget.ficheiro.tipo)),
      title: Text(widget.ficheiro.nome),
      subtitle: Text(_subtitulo()),
      trailing: _aAbrir
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.download_outlined, color: CoresLab.secundario),
      onTap: _aAbrir ? null : _abrir,
    );
  }
}

// Imagem em ecrã inteiro (Image.file lê o ficheiro guardado)
class VerImagem extends StatelessWidget {
  const VerImagem({super.key, required this.nome, required this.ficheiro});

  final String nome;
  final File ficheiro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(titulo: nome),
      body: Center(child: InteractiveViewer(child: Image.file(ficheiro))),
    );
  }
}
