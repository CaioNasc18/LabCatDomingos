import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../modelos/ficheiro_trabalho.dart';
import '../../servicos/ficheiro.dart';

import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../comum/ficheiros.dart';
import 'rascunho_encomenda.dart';

/*
PESSOA 3 (Barbara) — Nova encomenda, passo 3: Ficheiros e nota do pedido.
A nota extra faz parte do pedido da clínica.
Os ficheiros escolhidos são copiados logo para o telemóvel; só são
enviados à API depois de a encomenda ser criada (passo 4).
Aula 12: também se pode tirar uma foto (Câmara) ou escolher uma da
Galeria; segue o mesmo caminho dos outros ficheiros (outbox).
*/
class Passo3Ficheiros extends StatefulWidget {
  const Passo3Ficheiros({
    super.key,
    required this.rascunho,
    required this.aoSeguinte,
  });

  final RascunhoEncomenda rascunho;
  final VoidCallback aoSeguinte;

  @override
  State<Passo3Ficheiros> createState() => _Passo3FicheirosState();
}

class _Passo3FicheirosState extends State<Passo3Ficheiros> {
  late TextEditingController _controladorNota;

  @override
  void initState() {
    super.initState();
    _controladorNota = TextEditingController(text: widget.rascunho.notaExtra);
  }

  @override
  void dispose() {
    _controladorNota.dispose();
    super.dispose();
  }

  Future<void> _adicionarFicheiro() async {
    final escolhido = await const Ficheiro().escolher();
    if (escolhido == null || !mounted) return;
    setState(() {
      widget.rascunho.ficheiros.add(escolhido.path);
    });
  }

  Future<void> _tirarFoto(ImageSource origem) async {
    final foto = await const Ficheiro().fotografar(origem);
    if (foto == null || !mounted) return;
    setState(() {
      widget.rascunho.ficheiros.add(foto.path);
    });
  }

  void _removerFicheiro(String caminho) {
    setState(() {
      widget.rascunho.ficheiros.remove(caminho);
    });
  }

  void _seguinte() {
    widget.rascunho.notaExtra = _controladorNota.text.trim();
    widget.aoSeguinte();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const IndicadorPassos(atual: 3),
        const TituloSeccao(texto: 'Ficheiros e fotografias'),
        InkWell(
          borderRadius: BorderRadius.circular(CantosLab.cartao),
          onTap: _adicionarFicheiro,
          child: Cartao(
            filho: Column(
              children: [
                Icon(
                  Icons.upload_file_outlined,
                  size: 36,
                  color: CoresLab.dourado,
                ),
                SizedBox(height: 8),
                TextoDestacado(texto: 'Adicionar ficheiros'),
                SizedBox(height: 4),
                TextoSecundario(texto: 'STL, PDF ou fotografias (até 15 MB)'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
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
        for (final caminho in widget.rascunho.ficheiros)
          ListTile(
            // Fotografias mostram a miniatura; os outros tipos, o ícone
            leading: tipoDoFicheiro(caminho) == 'imagem'
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      File(caminho),
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  )
                : Icon(iconeDoTipo(tipoDoFicheiro(caminho))),
            title: Text(nomeOriginal(File(caminho))),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () => _removerFicheiro(caminho),
            ),
          ),
        const TituloSeccao(texto: 'Nota do pedido'),
        TextField(
          controller: _controladorNota,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Informação extra para o laboratório',
          ),
        ),
        const SizedBox(height: 20),
        BotaoPrincipal(texto: 'Seguinte', aoPressionar: _seguinte),
      ],
    );
  }
}
