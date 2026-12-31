import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/basededados.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'colocar_em_espera.dart';
import 'concluir_trabalho.dart';
import 'ficheiros_trabalho.dart';
import 'finalizar_etapa.dart';
import 'notas_trabalho.dart';
import 'historico_etapas.dart';
import 'ver_odontograma.dart';

/*
PESSOA 5 (Robin) — Executar trabalho (etapa em curso).
Aberto por: Início, Meus Trabalhos, Assumir e Detalhe da encomenda (Pessoa 4 (Flavio)).
"Notas" abre NotasTrabalho: ver as notas da encomenda e adicionar uma nova.
Cada ação abre um ecrã próprio; quando a ação termina (resultado true),
este ecrã fecha-se e volta à lista.
*/
class ExecutarTrabalho extends StatefulWidget {
  const ExecutarTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<ExecutarTrabalho> createState() => _ExecutarTrabalhoState();
}

class _ExecutarTrabalhoState extends State<ExecutarTrabalho> {
  final _servidor = const Servidor(url: urlApi);

  // Abre um ecrã de ação; se a ação terminou, volta à lista
  Future<void> _abrirAcao(Widget ecra) async {
    final terminou = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => ecra),
    );
    if (!mounted) return;
    if (terminou == true) {
      Navigator.pop(context, true);
    } else {
      setState(() {});
    }
  }

  // Notas: consultar e escrever no mesmo ecrã (NotasTrabalho)
  void _abrirNotas() {
    _abrirAcao(NotasTrabalho(trabalho: widget.trabalho));
  }

  void _colocarEmEspera() {
    _abrirAcao(ColocarEmEspera(trabalho: widget.trabalho));
  }

  void _finalizarEtapa() {
    _abrirAcao(FinalizarEtapa(trabalho: widget.trabalho));
  }

  // Abre o EcraCamera já com este trabalho escolhido; ao voltar sincroniza
  // (envia a fila de fotografias)
  Future<void> _fotografar() async {
    await context.push('/colaborador/camera', extra: widget.trabalho.id);
    await Basededados().sincronizar();
    if (mounted) setState(() {});
  }

  Future<void> _consultarFicheiros() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FicheirosTrabalho(trabalho: widget.trabalho),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _retomar() async {
    try {
      await _servidor.retomarTrabalho(widget.trabalho);
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
      return;
    }
    if (!mounted) return;
    setState(() {});
    mostrarMensagem(context, 'Trabalho retomado.');
  }

  void _concluirTrabalho() {
    _abrirAcao(ConcluirTrabalho(trabalho: widget.trabalho));
  }

  List<Widget> _construirItens() {
    final t = widget.trabalho;
    final e = _servidor.encomendaDoTrabalho(t);
    final emEspera = t.estado == EstadoTrabalho.espera;
    final itens = <Widget>[];
    if (emEspera) {
      itens.add(
        Cartao(
          filho: Text(
            'Em espera. Motivo: ${t.motivoEspera}',
            style: TextStyle(color: CoresLab.dourado),
          ),
        ),
      );
    }
    itens.add(
      Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TextoSecundario(texto: 'ETAPA ATUAL', tamanho: 10),
            Text(
              t.etapa,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
            ),
            Text('Iniciado: ${t.inicio}', style: const TextStyle(fontSize: 12)),
            TextoSecundario(texto: t.responsavel ?? colaboradorAtual),
          ],
        ),
      ),
    );
    itens.add(const SizedBox(height: 8));
    var totalNotas = 0;
    for (final n in DadosLocais.notas) {
      if (n.codigoEncomenda == widget.trabalho.codigoEncomenda) totalNotas++;
    }
    itens.add(
      ListTile(
        leading: const Icon(Icons.sticky_note_2_outlined),
        title: const Text('Notas'),
        subtitle: Text(
          totalNotas == 1
              ? '1 nota · ver ou adicionar'
              : '$totalNotas notas · ver ou adicionar',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: _abrirNotas,
      ),
    );
    itens.add(
      ListTile(
        leading: const Icon(Icons.folder_outlined),
        title: const Text('Consultar ficheiros'),
        subtitle: Text(
          '${_servidor.ficheirosDoTrabalho(t).length} ficheiro(s)',
        ),
        onTap: _consultarFicheiros,
      ),
    );
    itens.add(
      ListTile(
        leading: const Icon(Icons.photo_camera_outlined),
        title: const Text('Fotografar trabalho'),
        onTap: _fotografar,
      ),
    );
    itens.add(
      ListTile(
        leading: const Icon(Icons.grid_view),
        title: const Text('Ver odontograma'),
        subtitle: Text('Dentes ${resumoDentes(t.dentes)}'),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => VerOdontograma(trabalho: t)),
        ),
      ),
    );
    itens.add(
      ListTile(
        leading: const Icon(Icons.history),
        title: const Text('Histórico das etapas'),
        subtitle: Text('${t.concluidas.length} concluída(s)'),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => HistoricoEtapas(trabalho: t)),
        ),
      ),
    );
    itens.add(TextoSecundario(texto: 'Prazo global da encomenda: ${e.prazo}'));
    itens.add(const Divider(height: 30));
    // Ações: a principal em cima, as restantes com contorno por baixo
    if (emEspera) {
      itens.add(
        BotaoPrincipal(texto: 'Retomar trabalho', aoPressionar: _retomar),
      );
    } else {
      itens.add(
        BotaoPrincipal(texto: 'Finalizar etapa', aoPressionar: _finalizarEtapa),
      );
      itens.add(const SizedBox(height: 10));
      itens.add(
        BotaoComContorno(
          texto: 'Colocar em espera',
          aoPressionar: _colocarEmEspera,
        ),
      );
    }
    itens.add(const SizedBox(height: 10));
    itens.add(
      BotaoComContorno(
        texto: 'Concluir trabalho',
        aoPressionar: _concluirTrabalho,
      ),
    );
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: widget.trabalho.tipo,
        subtitulo: widget.trabalho.codigoEncomenda,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _construirItens(),
      ),
    );
  }
}
