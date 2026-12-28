import 'package:flutter/material.dart';

import '../../servicos/dados_locais.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'alterar_password.dart';
import 'definicoes_notificacoes.dart';

/*
PESSOA 1 (Neru) — Conta do Cliente e Perfil do Colaborador.
A opção Alterar palavra-passe abre o ecrã AlterarPassword.
A opção Notificações abre as definições (DefinicoesNotificacoes).
*/

// Opção que abre o ecrã Alterar palavra-passe
class OpcaoAlterarPassword extends StatelessWidget {
  const OpcaoAlterarPassword({super.key, required this.icone});

  final IconData icone;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icone, color: CoresLab.dourado),
    title: const Text('Alterar palavra-passe'),
    subtitle: const Text('Segurança da conta'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AlterarPassword()),
    ),
  );
}

// Opção que abre as definições das notificações
class OpcaoNotificacoes extends StatelessWidget {
  const OpcaoNotificacoes({super.key, required this.subtitulo});

  final String subtitulo;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(Icons.notifications_outlined, color: CoresLab.dourado),
    title: const Text('Notificações'),
    subtitle: Text(subtitulo),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const DefinicoesNotificacoes()),
    ),
  );
}

// Cabeçalho com iniciais, nome e descrição
class CabecalhoConta extends StatelessWidget {
  const CabecalhoConta({
    super.key,
    required this.iniciais,
    required this.nome,
    required this.descricao,
  });

  final String iniciais;
  final String nome;
  final String descricao;

  @override
  Widget build(BuildContext context) => Cartao(
    filho: Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: CoresLab.dourado,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Center(
            child: Text(
              iniciais,
              style: TextStyle(
                color: CoresLab.fundo,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextoDestacado(texto: nome, tamanho: 17),
            TextoSecundario(texto: descricao),
          ],
        ),
      ],
    ),
  );
}

// Iniciais para o círculo do cabeçalho (ex.: "Clínica Dente" -> "CD")
String iniciaisDe(String nome) {
  final partes = nome.trim().split(' ');
  var iniciais = '';
  for (final p in partes) {
    if (p.isNotEmpty && iniciais.length < 2) iniciais += p[0].toUpperCase();
  }
  return iniciais.isEmpty ? '?' : iniciais;
}

class ContaCliente extends StatelessWidget {
  const ContaCliente({super.key, required this.aoSair});

  final VoidCallback aoSair;

  @override
  Widget build(BuildContext context) {
    final morada = DadosLocais.moradaCliente;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        CabecalhoConta(
          iniciais: iniciaisDe(clienteAtual),
          nome: clienteAtual,
          descricao: morada.isEmpty
              ? 'Clínica dentária'
              : 'Clínica dentária · $morada',
        ),
        Cartao(
          filho: Column(
            children: [
              LinhaDado(rotulo: 'NIF', valor: DadosLocais.nifCliente),
              LinhaDado(rotulo: 'E-mail', valor: DadosLocais.email),
            ],
          ),
        ),
        const OpcaoNotificacoes(subtitulo: 'Encomendas e notas'),
        const OpcaoAlterarPassword(icone: Icons.shield_outlined),
        Divider(height: 30, color: CoresLab.linha),
        BotaoPrincipal(texto: 'Sair', aoPressionar: aoSair),
      ],
    );
  }
}

class PerfilColaborador extends StatelessWidget {
  const PerfilColaborador({super.key, required this.aoSair});

  final VoidCallback aoSair;

  @override
  Widget build(BuildContext context) {
    final administrador = DadosLocais.perfil == 'administrador';
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        CabecalhoConta(
          iniciais: iniciaisDe(colaboradorAtual),
          nome: colaboradorAtual,
          descricao: administrador
              ? 'Administrador'
              : 'Técnico de prótese dentária',
        ),
        Cartao(
          filho: Column(
            children: [
              LinhaDado(rotulo: 'E-mail', valor: DadosLocais.email),
              const LinhaDado(
                rotulo: 'Laboratório',
                valor: 'Catarina Domingos',
              ),
            ],
          ),
        ),
        const OpcaoNotificacoes(subtitulo: 'Trabalhos encaminhados e notas'),
        const OpcaoAlterarPassword(icone: Icons.key_outlined),
        Divider(height: 30, color: CoresLab.linha),
        BotaoPrincipal(texto: 'Sair', aoPressionar: aoSair),
      ],
    );
  }
}
