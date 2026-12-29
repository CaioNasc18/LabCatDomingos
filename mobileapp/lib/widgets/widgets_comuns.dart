import 'package:flutter/material.dart';

import '../servicos/basededados.dart';
import '../servicos/preferencias_notificacoes.dart';
import '../tema.dart';

/*
PESSOA 1 (Neru) — Widgets reutilizáveis da aplicação.
Regra do grupo: só a Pessoa 1 (Neru) altera este ficheiro. Um widget que só
é usado numa área fica na pasta dessa área.
*/

// AppBar com título dourado e subtítulo
class MinhaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MinhaAppBar({
    super.key,
    required this.titulo,
    this.subtitulo = '',
    this.acoes = const [],
    this.aoVoltar,
  });

  final String titulo;
  final String subtitulo;
  final List<Widget> acoes;
  // Seta de voltar à mão (para passos dentro do mesmo ecrã)
  final VoidCallback? aoVoltar;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 72,
      leading: aoVoltar == null
          ? null
          : IconButton(icon: const Icon(Icons.arrow_back), onPressed: aoVoltar),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: CoresLab.dourado,
            ),
          ),
          TextoSecundario(texto: subtitulo.toUpperCase(), tamanho: 10),
        ],
      ),
      actions: acoes,
    );
  }
}

// Texto em cor secundária (legendas, datas, médicos)
class TextoSecundario extends StatelessWidget {
  const TextoSecundario({super.key, required this.texto, this.tamanho = 12});

  final String texto;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: TextStyle(color: CoresLab.secundario, fontSize: tamanho),
  );
}

// Texto em destaque (negrito)
class TextoDestacado extends StatelessWidget {
  const TextoDestacado({super.key, required this.texto, this.tamanho = 14});

  final String texto;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: TextStyle(fontSize: tamanho, fontWeight: FontWeight.w600),
  );
}

// Título de secção (ex.: "Encomendas recentes")
class TituloSeccao extends StatelessWidget {
  const TituloSeccao({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: CoresLab.dourado,
      ),
    ),
  );
}

// Botão principal (ElevatedButton). Se aoPressionar for null, fica desativado.
class BotaoPrincipal extends StatelessWidget {
  const BotaoPrincipal({
    super.key,
    required this.texto,
    required this.aoPressionar,
  });

  final String texto;
  final VoidCallback? aoPressionar;

  @override
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: aoPressionar,
    child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

// Botão secundário (TextButton)
class BotaoSecundario extends StatelessWidget {
  const BotaoSecundario({
    super.key,
    required this.texto,
    required this.aoPressionar,
  });

  final String texto;
  final VoidCallback? aoPressionar;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: aoPressionar,
    child: Text(texto, style: TextStyle(color: CoresLab.creme)),
  );
}

// Botão com contorno (OutlinedButton)
class BotaoComContorno extends StatelessWidget {
  const BotaoComContorno({
    super.key,
    required this.texto,
    required this.aoPressionar,
  });

  final String texto;
  final VoidCallback? aoPressionar;

  @override
  Widget build(BuildContext context) =>
      OutlinedButton(onPressed: aoPressionar, child: Text(texto));
}

// Botão de ícone (IconButton)
class BotaoIcone extends StatelessWidget {
  const BotaoIcone({
    super.key,
    required this.icone,
    required this.aoPressionar,
  });

  final IconData icone;
  final VoidCallback? aoPressionar;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: aoPressionar,
    icon: Icon(icone, color: CoresLab.creme),
  );
}

// Botão da AppBar que troca entre tema claro e escuro (guardado no telemóvel).
// Mostra o ícone do modo para onde se vai: sol no escuro, lua no claro.
class BotaoTema extends StatelessWidget {
  const BotaoTema({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: CoresLab.claro ? 'Tema escuro' : 'Tema claro',
    onPressed: () => mudarTema(!CoresLab.claro),
    icon: Icon(
      CoresLab.claro ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
      color: CoresLab.creme,
    ),
  );
}

// Aviso "N alterações por enviar": aparece por baixo da barra de cima
// enquanto houver coisas feitas sem rede que ainda não chegaram ao servidor
// (outbox e fotos). "Enviar agora" tenta sincronizar.
class AvisoPorEnviar extends StatelessWidget {
  const AvisoPorEnviar({super.key, required this.aoTentar});

  final VoidCallback aoTentar;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: porEnviar,
    builder: (context, numero, filho) {
      if (numero == 0) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: CoresLab.cartao,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: CoresLab.dourado),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_upload_outlined,
              color: CoresLab.dourado,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                numero == 1
                    ? '1 alteração por enviar'
                    : '$numero alterações por enviar',
                style: TextStyle(color: CoresLab.creme, fontSize: 13),
              ),
            ),
            BotaoSecundario(texto: 'Enviar agora', aoPressionar: aoTentar),
          ],
        ),
      );
    },
  );
}

// Ícone das Notificações na barra de baixo, com o número de não lidas.
// Ouve naoLidas (preferencias_notificacoes.dart): muda sozinho depois de
// sincronizar ou de abrir uma notificação.
class IconeNotificacoes extends StatelessWidget {
  const IconeNotificacoes({super.key, this.selecionado = false});

  final bool selecionado;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: naoLidas,
    builder: (context, numero, filho) => Badge(
      isLabelVisible: numero > 0,
      label: Text(numero > 99 ? '99+' : '$numero'),
      backgroundColor: CoresLab.dourado,
      textColor: CoresLab.fundo,
      child: Icon(
        selecionado ? Icons.notifications : Icons.notifications_outlined,
      ),
    ),
  );
}

// Botão de escolha: preenchido quando selecionado, com contorno quando não.
class BotaoEscolha extends StatelessWidget {
  const BotaoEscolha({
    super.key,
    required this.texto,
    required this.selecionado,
    required this.aoPressionar,
  });

  final String texto;
  final bool selecionado;
  final VoidCallback aoPressionar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8, bottom: 8),
    child: selecionado
        ? ElevatedButton(
            onPressed: aoPressionar,
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
            child: Text(texto),
          )
        : OutlinedButton(
            onPressed: aoPressionar,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
            child: Text(texto),
          ),
  );
}

// Opção de uma lista (ListTile) com um ícone de selecionado.
// Usada em vez de listas pendentes (dropdown), por decisão do grupo.
class OpcaoLista extends StatelessWidget {
  const OpcaoLista({
    super.key,
    required this.texto,
    required this.selecionada,
    required this.aoTocar,
  });

  final String texto;
  final bool selecionada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(
      selecionada ? Icons.radio_button_checked : Icons.radio_button_off,
      color: selecionada ? CoresLab.creme : CoresLab.secundario,
    ),
    title: Text(texto),
    onTap: aoTocar,
  );
}

// Etiqueta de estado (Por aprovar, Em processamento, Em espera, Concluído)
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado({super.key, required this.estado});

  final String estado;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      border: Border.all(color: CoresLab.creme),
      borderRadius: BorderRadius.circular(CantosLab.etiqueta),
    ),
    child: Text(
      estado,
      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
    ),
  );
}

// Etiqueta dourada da etapa (só aparece ao colaborador)
class EtiquetaEtapa extends StatelessWidget {
  const EtiquetaEtapa({super.key, required this.etapa});

  final String etapa;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: CoresLab.fundoDourado,
      border: Border.all(color: CoresLab.dourado),
      borderRadius: BorderRadius.circular(CantosLab.etiqueta),
    ),
    child: Text(
      etapa,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.bold,
        color: CoresLab.dourado,
      ),
    ),
  );
}

// Chave do ScaffoldMessenger da app (main.dart): permite mostrar avisos
// a partir dos serviços, que não têm BuildContext
final chaveAvisos = GlobalKey<ScaffoldMessengerState>();

void avisar(String texto) {
  chaveAvisos.currentState?.showSnackBar(SnackBar(content: Text(texto)));
}

// Mensagem curta no fundo do ecrã (ex.: erro devolvido pela API)
void mostrarMensagem(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

// Caixa base dos cartões
// aoTocar (opcional): o cartão inteiro passa a ser clicável,
// com o efeito de toque (InkWell) dentro dos cantos arredondados.
class Cartao extends StatelessWidget {
  const Cartao({super.key, required this.filho, this.aoTocar});

  final Widget filho;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final cantos = BorderRadius.circular(CantosLab.cartao);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: CoresLab.cartao,
        shape: RoundedRectangleBorder(
          borderRadius: cantos,
          side: BorderSide(color: CoresLab.linha),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(padding: const EdgeInsets.all(14), child: filho),
        ),
      ),
    );
  }
}

// Linha "rótulo — valor" usada nos detalhes
class LinhaDado extends StatelessWidget {
  const LinhaDado({super.key, required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextoSecundario(texto: rotulo),
        const SizedBox(width: 12),
        // Flexible: um valor longo passa para a linha seguinte (sem overflow)
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

// Número + legenda (resumo do Início)
class NumeroResumo extends StatelessWidget {
  const NumeroResumo({super.key, required this.valor, required this.legenda});

  final int valor;
  final String legenda;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        '$valor',
        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      TextoSecundario(texto: legenda, tamanho: 11),
    ],
  );
}

// Cartão com os quatro números do Início, lado a lado (Row)
class CartaoResumo extends StatelessWidget {
  const CartaoResumo({super.key, required this.numeros});

  final List<NumeroResumo> numeros;

  @override
  Widget build(BuildContext context) => Cartao(
    filho: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: numeros,
    ),
  );
}

// Logótipo do projeto (imagem em assets/imagens)
// vertical: "LAB" com o nome por baixo; horizontal: nome à direita
class LogoLab extends StatelessWidget {
  const LogoLab({super.key, this.vertical = true, this.largura = 260});

  final bool vertical;
  final double largura;

  @override
  Widget build(BuildContext context) => Center(
    child: Image.asset(
      vertical
          ? 'assets/imagens/logo_lab_vertical.png'
          : 'assets/imagens/logo_lab.png',
      width: largura,
    ),
  );
}

// Aviso de carregamento (FutureBuilder em curso)
class AguardaDados extends StatelessWidget {
  const AguardaDados({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox(width: 60, height: 60, child: CircularProgressIndicator()),
  );
}

// Aviso de erro (FutureBuilder com erro)
class ErroDados extends StatelessWidget {
  const ErroDados({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('Ocorreu um erro'));
}

// Conteúdo provisório de um separador ainda por desenvolver
class EcraEmConstrucao extends StatelessWidget {
  const EcraEmConstrucao({super.key, required this.nome});

  final String nome;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.construction, color: CoresLab.dourado, size: 40),
        const SizedBox(height: 12),
        Text(nome, style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 4),
        const TextoSecundario(texto: 'Parte de outro elemento do grupo'),
      ],
    ),
  );
}

// Ecrã completo provisório (com AppBar) para ecrãs abertos com Navigator
class PaginaEmConstrucao extends StatelessWidget {
  const PaginaEmConstrucao({super.key, required this.nome});

  final String nome;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: MinhaAppBar(titulo: nome),
    body: EcraEmConstrucao(nome: nome),
  );
}
