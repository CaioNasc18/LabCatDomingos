import 'package:flutter/material.dart';

import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'campo_password.dart';

/*
PESSOA 2 (Caio) — Alterar a palavra-passe (Conta do cliente e Perfil do colaborador).
A API confirma a palavra-passe atual e grava a nova (formato do Django,
também serve para o backoffice). Precisa de rede.
*/
class AlterarPassword extends StatefulWidget {
  const AlterarPassword({super.key});

  @override
  State<AlterarPassword> createState() => _AlterarPasswordState();
}

class _AlterarPasswordState extends State<AlterarPassword> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorAtual;
  late TextEditingController _controladorNova;
  late TextEditingController _controladorRepetir;
  bool _aGuardar = false;
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    _controladorAtual = TextEditingController();
    _controladorNova = TextEditingController();
    _controladorRepetir = TextEditingController();
  }

  @override
  void dispose() {
    _controladorAtual.dispose();
    _controladorNova.dispose();
    _controladorRepetir.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final atual = _controladorAtual.text;
    final nova = _controladorNova.text;
    if (atual.isEmpty) {
      setState(() {
        _mensagem = 'Indique a palavra-passe atual.';
      });
      return;
    }
    final erro = erroNovaPassword(nova, _controladorRepetir.text);
    if (erro != null) {
      setState(() {
        _mensagem = erro;
      });
      return;
    }
    if (nova == atual) {
      setState(() {
        _mensagem = 'A nova palavra-passe tem de ser diferente da atual.';
      });
      return;
    }
    setState(() {
      _aGuardar = true;
      _mensagem = 'A contactar o servidor...';
    });
    try {
      final resposta = await _servidor.alterarPassword(atual, nova);
      if (!mounted) return;
      mostrarMensagem(context, resposta);
      Navigator.pop(context);
      return;
    } on ErroApi catch (e) {
      setState(() {
        _mensagem = e.mensagem;
      });
    } catch (e) {
      setState(() {
        _mensagem = 'Sem ligação ao servidor. Tente quando tiver rede.';
      });
    }
    if (mounted) {
      setState(() {
        _aGuardar = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MinhaAppBar(
        titulo: 'Alterar palavra-passe',
        subtitulo: 'Segurança da conta',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CampoPassword(
            controlador: _controladorAtual,
            rotulo: 'Palavra-passe atual',
          ),
          CampoPassword(
            controlador: _controladorNova,
            rotulo: 'Nova palavra-passe',
          ),
          CampoPassword(
            controlador: _controladorRepetir,
            rotulo: 'Repetir a nova palavra-passe',
          ),
          const TextoSecundario(
            texto: 'Mínimo 8 caracteres, com letras e números.',
          ),
          const SizedBox(height: 8),
          Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
          const SizedBox(height: 16),
          BotaoPrincipal(
            texto: _aGuardar ? 'A guardar...' : 'Guardar',
            aoPressionar: _aGuardar ? null : _guardar,
          ),
        ],
      ),
    );
  }
}
