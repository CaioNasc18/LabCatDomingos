import 'package:flutter/material.dart';

import '../../modelos/nota.dart';
import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_nova/adicionar_ficheiro.dart';

/*
PESSOA 5 (Robin) — Nova nota na etapa em curso.
Visibilidade: Interna ou Visível para o cliente.
"+ Adicionar ficheiro" abre o ecrã da Pessoa 3 (Barbara).
Devolve false ao fechar: a nota não termina a etapa.
*/
class NovaNota extends StatefulWidget {
  const NovaNota({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<NovaNota> createState() => _NovaNotaState();
}

class _NovaNotaState extends State<NovaNota> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorNota;
  bool _visivelCliente = false;
  String _ficheiro = '';
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    _controladorNota = TextEditingController();
  }

  @override
  void dispose() {
    _controladorNota.dispose();
    super.dispose();
  }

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

  Future<void> _adicionarFicheiro() async {
    final ficheiro = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => AdicionarFicheiroColaborador(
          codigoEncomenda: widget.trabalho.codigoEncomenda,
          etapa: widget.trabalho.etapa,
          idTrabalho: widget.trabalho.id,
        ),
      ),
    );
    if (ficheiro != null && ficheiro.isNotEmpty) {
      setState(() {
        _ficheiro = ficheiro;
      });
    }
  }

  Future<void> _enviar() async {
    final texto = _controladorNota.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _mensagem = 'Escreva a nota antes de enviar.';
      });
      return;
    }
    try {
      await _servidor.adicionarNota(
        Nota(
          idTrabalho: widget.trabalho.id,
          codigoEncomenda: widget.trabalho.codigoEncomenda,
          trabalho: widget.trabalho.tipo,
          autor: '$colaboradorAtual · ${widget.trabalho.etapa}',
          data: _servidor.agora(),
          texto: texto,
          visivelCliente: _visivelCliente,
          ficheiro: _ficheiro,
        ),
      );
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
      return;
    }
    if (mounted) {
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Nova nota',
        subtitulo:
            '${widget.trabalho.codigoEncomenda} · ${widget.trabalho.tipo}',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Cartao(
            filho: Text(
              'Etapa: ${widget.trabalho.etapa} · $colaboradorAtual',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          TextField(
            controller: _controladorNota,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Nota'),
          ),
          const SizedBox(height: 6),
          const TextoSecundario(
            texto: 'Registe detalhes úteis para a continuidade do trabalho.',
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
                ? 'O cliente vai ver esta nota e recebe uma notificação.'
                : 'Notas internas não são visíveis pelo cliente.',
          ),
          const SizedBox(height: 16),
          BotaoComContorno(
            texto: _ficheiro.isEmpty
                ? '+ Adicionar ficheiro'
                : 'Ficheiro: $_ficheiro',
            aoPressionar: _adicionarFicheiro,
          ),
          const SizedBox(height: 10),
          Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
          const SizedBox(height: 10),
          BotaoPrincipal(texto: 'Enviar nota', aoPressionar: _enviar),
        ],
      ),
    );
  }
}
