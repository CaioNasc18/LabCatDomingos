import 'package:flutter/material.dart';

import '../../modelos/encomenda.dart';
import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_consulta/notas_encomenda.dart';

/*
PESSOA 4 (Flavio) — ADMINISTRADOR — Aceitar um pedido.
Mostra o pedido da clínica (paciente, médico, trabalhos e dentes) e pede a
data limite (calendário, a partir de amanhã), como no backoffice.
Ao aceitar, os trabalhos passam a "Por iniciar" e ficam disponíveis para
os colaboradores (sp_aceitar_encomenda na BD).
*/
class AceitarPedido extends StatefulWidget {
  const AceitarPedido({super.key, required this.encomenda});

  final Encomenda encomenda;

  @override
  State<AceitarPedido> createState() => _AceitarPedidoState();
}

class _AceitarPedidoState extends State<AceitarPedido> {
  final _servidor = const Servidor(url: urlApi);
  final _controladorData = TextEditingController();
  DateTime? _dataLimite;
  bool _aAceitar = false;
  String _mensagem = '';

  @override
  void dispose() {
    _controladorData.dispose();
    super.dispose();
  }

  String _formatar(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _escolherData() async {
    final hoje = DateTime.now();
    final amanha = DateTime(hoje.year, hoje.month, hoje.day + 1);
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _dataLimite ?? amanha.add(const Duration(days: 6)),
      firstDate: amanha,
      lastDate: DateTime(hoje.year + 2, 12, 31),
      helpText: 'Data limite',
    );
    if (escolhida == null) return;
    setState(() {
      _dataLimite = escolhida;
      _controladorData.text = _formatar(escolhida);
      _mensagem = '';
    });
  }

  Future<void> _aceitar() async {
    final data = _dataLimite;
    if (data == null) {
      setState(() {
        _mensagem = 'Escolha a data limite.';
      });
      return;
    }
    setState(() {
      _aAceitar = true;
    });
    try {
      await _servidor.aceitarEncomenda(widget.encomenda, data);
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _aAceitar = false;
      });
      mostrarMensagem(context, e.mensagem);
      return;
    }
    if (!mounted) return;
    mostrarMensagem(context, 'Pedido ${widget.encomenda.codigo} aceite.');
    Navigator.pop(context, true);
  }

  void _verNotas() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            NotasEncomendaColaborador(codigo: widget.encomenda.codigo),
      ),
    );
  }

  Widget _trabalho(Trabalho t) => Cartao(
    filho: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextoDestacado(texto: t.tipo),
        const SizedBox(height: 2),
        TextoSecundario(
          texto: '${t.natureza} · dentes ${resumoDentes(t.dentes)}',
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final e = widget.encomenda;
    return Scaffold(
      appBar: MinhaAppBar(titulo: e.codigo, subtitulo: 'Aceitar pedido'),
      body: FutureBuilder<List<Trabalho>>(
        future: _servidor.trabalhosDaEncomenda(e.codigo),
        builder: (context, snapshot) {
          final trabalhos = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Cartao(
                filho: Column(
                  children: [
                    LinhaDado(rotulo: 'Clínica', valor: e.clinica),
                    LinhaDado(rotulo: 'Médico', valor: e.medico),
                    LinhaDado(
                      rotulo: 'Paciente',
                      valor: '${e.paciente} (${e.idadePaciente} anos)',
                    ),
                    LinhaDado(rotulo: 'Cor', valor: e.cor),
                    LinhaDado(rotulo: 'Consulta', valor: e.proximaConsulta),
                    LinhaDado(rotulo: 'Pedido em', valor: e.dataCriacao),
                    LinhaDado(
                      rotulo: 'Ficheiros',
                      valor: '${e.ficheiros.length}',
                    ),
                  ],
                ),
              ),
              if (e.notaExtra.isNotEmpty) ...[
                const TituloSeccao(texto: 'Nota do pedido'),
                Cartao(filho: Text(e.notaExtra)),
              ],
              TituloSeccao(texto: 'Trabalhos (${trabalhos.length})'),
              for (final t in trabalhos) _trabalho(t),
              BotaoComContorno(texto: 'Ver notas', aoPressionar: _verNotas),
              const TituloSeccao(texto: 'Data limite'),
              TextField(
                readOnly: true,
                onTap: _escolherData,
                controller: _controladorData,
                decoration: const InputDecoration(
                  labelText: 'Data limite *',
                  hintText: 'Toque para escolher no calendário',
                  prefixIcon: Icon(Icons.event_outlined),
                ),
              ),
              const SizedBox(height: 8),
              Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
              const SizedBox(height: 12),
              BotaoPrincipal(
                texto: _aAceitar ? 'A aceitar...' : 'Aceitar pedido',
                aoPressionar: _aAceitar ? null : _aceitar,
              ),
            ],
          );
        },
      ),
    );
  }
}
