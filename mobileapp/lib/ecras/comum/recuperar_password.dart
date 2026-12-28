import 'package:flutter/material.dart';

import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'campo_password.dart';

/*
PESSOA 2 (Caio) — Recuperar a palavra-passe (aberto no login, "Esqueceu-se da palavra-passe?").
Passo 1: o e-mail. A API envia um código de 6 dígitos para esse e-mail.
Passo 2: o código e a nova palavra-passe. Se a API aceitar, volta ao
login com a mensagem de sucesso (Navigator.pop com o texto).
Precisa de rede: sem ligação mostra o aviso e não avança.
*/
class RecuperarPassword extends StatefulWidget {
  const RecuperarPassword({super.key, this.emailInicial = ''});

  final String emailInicial;

  @override
  State<RecuperarPassword> createState() => _RecuperarPasswordState();
}

class _RecuperarPasswordState extends State<RecuperarPassword> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorEmail;
  late TextEditingController _controladorCodigo;
  late TextEditingController _controladorNova;
  late TextEditingController _controladorRepetir;
  int _passo = 1;
  bool _aEnviar = false;
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    _controladorEmail = TextEditingController(text: widget.emailInicial);
    _controladorCodigo = TextEditingController();
    _controladorNova = TextEditingController();
    _controladorRepetir = TextEditingController();
  }

  @override
  void dispose() {
    _controladorEmail.dispose();
    _controladorCodigo.dispose();
    _controladorNova.dispose();
    _controladorRepetir.dispose();
    super.dispose();
  }

  String get _email => _controladorEmail.text.trim().toLowerCase();

  Future<void> _pedirCodigo() async {
    if (!_email.contains('@')) {
      setState(() {
        _mensagem = 'Indique um e-mail válido.';
      });
      return;
    }
    setState(() {
      _aEnviar = true;
      _mensagem = 'A contactar o servidor (pode demorar até 1 minuto)...';
    });
    try {
      final resposta = await _servidor.pedirCodigoRecuperacao(_email);
      setState(() {
        _passo = 2;
        _mensagem = resposta;
      });
    } on ErroApi catch (e) {
      setState(() {
        _mensagem = e.mensagem;
      });
    } catch (e) {
      setState(() {
        _mensagem = 'Sem ligação ao servidor. Verifique a rede.';
      });
    }
    if (mounted) {
      setState(() {
        _aEnviar = false;
      });
    }
  }

  Future<void> _confirmar() async {
    final codigo = _controladorCodigo.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(codigo)) {
      setState(() {
        _mensagem = 'O código tem 6 dígitos.';
      });
      return;
    }
    final erro = erroNovaPassword(
      _controladorNova.text,
      _controladorRepetir.text,
    );
    if (erro != null) {
      setState(() {
        _mensagem = erro;
      });
      return;
    }
    setState(() {
      _aEnviar = true;
      _mensagem = '';
    });
    try {
      final resposta = await _servidor.confirmarRecuperacao(
        _email,
        codigo,
        _controladorNova.text,
      );
      if (mounted) Navigator.pop(context, resposta);
      return;
    } on ErroApi catch (e) {
      setState(() {
        _mensagem = e.mensagem;
      });
    } catch (e) {
      setState(() {
        _mensagem = 'Sem ligação ao servidor. Verifique a rede.';
      });
    }
    if (mounted) {
      setState(() {
        _aEnviar = false;
      });
    }
  }

  // Voltar ao passo 1 (e-mail errado ou código não chegou)
  void _voltarAoEmail() {
    setState(() {
      _passo = 1;
      _mensagem = '';
    });
  }

  List<Widget> _passoEmail() => [
    const TextoSecundario(
      texto:
          'Indique o e-mail da sua conta. Vai receber um código de 6 dígitos, '
          'válido durante 1 hora.',
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _controladorEmail,
      keyboardType: TextInputType.emailAddress,
      decoration: const InputDecoration(
        labelText: 'E-mail',
        prefixIcon: Icon(Icons.mail_outline),
      ),
    ),
    const SizedBox(height: 8),
    Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
    const SizedBox(height: 16),
    BotaoPrincipal(
      texto: _aEnviar ? 'A enviar...' : 'Enviar código',
      aoPressionar: _aEnviar ? null : _pedirCodigo,
    ),
  ];

  List<Widget> _passoCodigo() => [
    Cartao(
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mark_email_read_outlined, color: CoresLab.dourado),
              SizedBox(width: 8),
              TextoDestacado(texto: 'Verifique o seu e-mail'),
            ],
          ),
          const SizedBox(height: 6),
          TextoSecundario(texto: _email),
        ],
      ),
    ),
    TextField(
      controller: _controladorCodigo,
      keyboardType: TextInputType.number,
      maxLength: 6,
      decoration: const InputDecoration(
        labelText: 'Código de 6 dígitos',
        prefixIcon: Icon(Icons.pin_outlined),
      ),
    ),
    const SizedBox(height: 8),
    CampoPassword(controlador: _controladorNova, rotulo: 'Nova palavra-passe'),
    CampoPassword(
      controlador: _controladorRepetir,
      rotulo: 'Repetir a nova palavra-passe',
    ),
    const TextoSecundario(texto: 'Mínimo 8 caracteres, com letras e números.'),
    const SizedBox(height: 8),
    Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
    const SizedBox(height: 16),
    BotaoPrincipal(
      texto: _aEnviar ? 'A guardar...' : 'Guardar nova palavra-passe',
      aoPressionar: _aEnviar ? null : _confirmar,
    ),
    const SizedBox(height: 10),
    BotaoComContorno(
      texto: 'Pedir novo código',
      aoPressionar: _aEnviar ? null : _voltarAoEmail,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Recuperar conta',
        subtitulo: _passo == 1
            ? 'Passo 1 de 2 · E-mail'
            : 'Passo 2 de 2 · Código',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _passo == 1 ? _passoEmail() : _passoCodigo(),
      ),
    );
  }
}
