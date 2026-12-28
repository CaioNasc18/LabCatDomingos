import 'dart:io';

import 'package:flutter/material.dart';

import '../../modelos/ficheiro_trabalho.dart';
import '../../servicos/ficheiro.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../comum/ficheiros.dart';

/*
PESSOA 3 (Barbara) — Adicionar ficheiro (versão do colaborador).
Aberto pelo ecrã Nova nota e por Consultar ficheiros (Pessoa 5 (Robin)).

O ficheiro escolhido é copiado logo para o telemóvel (Ficheiro.escolher) e
enviado em multipart pelo outbox: sem rede, fica guardado e segue depois.
Devolve o nome do ficheiro (para a nota o referir).
*/
class AdicionarFicheiroColaborador extends StatefulWidget {
  const AdicionarFicheiroColaborador({
    super.key,
    required this.codigoEncomenda,
    required this.etapa,
    required this.idTrabalho,
  });

  final String codigoEncomenda;
  final String etapa;
  final int idTrabalho;

  @override
  State<AdicionarFicheiroColaborador> createState() =>
      _AdicionarFicheiroColaboradorState();
}

class _AdicionarFicheiroColaboradorState
    extends State<AdicionarFicheiroColaborador> {
  final _servidor = const Servidor(url: urlApi);
  bool _visivelCliente = false;
  File? _ficheiro;
  bool _aEnviar = false;

  void _escolherInterna() {
    setState(() {
      _visivelCliente = false;
    });
  }

  void _escolherVisivel() {
    setState(() {
      _visivelCliente = true;
    });
  }

  Future<void> _escolherFicheiro() async {
    final escolhido = await const Ficheiro().escolher();
    if (escolhido == null || !mounted) return;
    setState(() {
      _ficheiro = escolhido;
    });
  }

  Future<void> _guardar() async {
    final ficheiro = _ficheiro;
    if (ficheiro == null) return;
    setState(() {
      _aEnviar = true;
    });
    try {
      await _servidor.enviarFicheiro(
        idTrabalho: widget.idTrabalho,
        local: ficheiro,
        visivelCliente: _visivelCliente,
      );
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _aEnviar = false;
      });
      mostrarMensagem(context, e.mensagem);
      return;
    }
    if (mounted) Navigator.pop(context, nomeOriginal(ficheiro));
  }

  @override
  Widget build(BuildContext context) {
    final ficheiro = _ficheiro;
    final nome = ficheiro == null ? '' : nomeOriginal(ficheiro);
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Adicionar ficheiro',
        subtitulo: '${widget.codigoEncomenda} · ${widget.etapa}',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(CantosLab.cartao),
            onTap: _aEnviar ? null : _escolherFicheiro,
            child: Cartao(
              filho: Column(
                children: [
                  Icon(
                    ficheiro == null
                        ? Icons.upload_file_outlined
                        : iconeDoTipo(tipoDoFicheiro(nome)),
                    size: 40,
                    color: CoresLab.dourado,
                  ),
                  const SizedBox(height: 8),
                  TextoDestacado(
                    texto: ficheiro == null ? 'Escolher ficheiro' : nome,
                  ),
                  const SizedBox(height: 4),
                  TextoSecundario(
                    texto: ficheiro == null
                        ? 'Fotografia, STL ou PDF (até 15 MB)'
                        : 'Toque para escolher outro',
                  ),
                ],
              ),
            ),
          ),
          const TituloSeccao(texto: 'Visibilidade'),
          Row(
            children: [
              BotaoEscolha(
                texto: 'Interna',
                selecionado: !_visivelCliente,
                aoPressionar: _escolherInterna,
              ),
              BotaoEscolha(
                texto: 'Visível para o cliente',
                selecionado: _visivelCliente,
                aoPressionar: _escolherVisivel,
              ),
            ],
          ),
          TextoSecundario(
            texto: _visivelCliente
                ? 'O cliente vai poder ver este ficheiro.'
                : 'Ficheiros internos não são visíveis pelo cliente.',
          ),
          const SizedBox(height: 24),
          BotaoPrincipal(
            texto: _aEnviar ? 'A enviar...' : 'Guardar',
            aoPressionar: ficheiro == null || _aEnviar ? null : _guardar,
          ),
        ],
      ),
    );
  }
}
