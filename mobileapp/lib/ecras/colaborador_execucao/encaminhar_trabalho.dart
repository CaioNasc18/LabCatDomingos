import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 5 (Robin) — Encaminhar trabalho para um colega.
O administrador também aparece na lista de colaboradores.
*/
class EncaminharTrabalho extends StatefulWidget {
  const EncaminharTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<EncaminharTrabalho> createState() => _EncaminharTrabalhoState();
}

class _EncaminharTrabalhoState extends State<EncaminharTrabalho> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorObservacao;
  late List<String> _etapasSeguintes;
  late String _proximaEtapa;
  late String _colaborador;

  @override
  void initState() {
    super.initState();
    _controladorObservacao = TextEditingController();
    _etapasSeguintes = <String>[];
    for (final e in _servidor.etapasPorExecutar(widget.trabalho)) {
      if (e != widget.trabalho.etapa) {
        _etapasSeguintes.add(e);
      }
    }
    _proximaEtapa = _etapasSeguintes.isEmpty ? '' : _etapasSeguintes[0];
    final lista = _servidor.listaColaboradores();
    _colaborador = lista.isEmpty ? '' : lista[0];
  }

  @override
  void dispose() {
    _controladorObservacao.dispose();
    super.dispose();
  }

  void _escolherEtapa(String etapa) {
    setState(() {
      _proximaEtapa = etapa;
    });
  }

  void _escolherColaborador(String nome) {
    setState(() {
      _colaborador = nome;
    });
  }

  Future<void> _encaminhar() async {
    if (_colaborador.isEmpty) {
      mostrarMensagem(context, 'Não há colaboradores para encaminhar.');
      return;
    }
    try {
      // A observação fica registada na própria etapa (o colega vê-a)
      await _servidor.finalizarEtapa(
        widget.trabalho,
        proximaEtapa: _proximaEtapa,
        colaborador: _colaborador,
        observacoes: _controladorObservacao.text.trim(),
      );
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
      return;
    }
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  List<Widget> _construirItens() {
    final itens = <Widget>[
      Cartao(
        filho: LinhaDado(
          rotulo: 'Etapa concluída',
          valor: widget.trabalho.etapa,
        ),
      ),
      const TituloSeccao(texto: 'Selecionar próxima etapa'),
    ];
    for (final etapa in _etapasSeguintes) {
      itens.add(
        OpcaoLista(
          texto: etapa,
          selecionada: _proximaEtapa == etapa,
          aoTocar: () => _escolherEtapa(etapa),
        ),
      );
    }
    itens.add(const TituloSeccao(texto: 'Selecionar colaborador'));
    for (final nome in _servidor.listaColaboradores()) {
      itens.add(
        OpcaoLista(
          texto: nome,
          selecionada: _colaborador == nome,
          aoTocar: () => _escolherColaborador(nome),
        ),
      );
    }
    itens.add(const SizedBox(height: 12));
    itens.add(
      TextField(
        controller: _controladorObservacao,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Observação (opcional)'),
      ),
    );
    itens.add(const SizedBox(height: 12));
    itens.add(
      Cartao(
        filho: Text(
          '$_colaborador receberá uma notificação de encaminhamento '
          'da etapa $_proximaEtapa.',
        ),
      ),
    );
    itens.add(BotaoPrincipal(texto: 'Encaminhar', aoPressionar: _encaminhar));
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Encaminhar trabalho',
        subtitulo:
            '${widget.trabalho.codigoEncomenda} · ${widget.trabalho.tipo}',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _construirItens(),
      ),
    );
  }
}
