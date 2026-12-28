import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../servicos/basededados.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'recuperar_password.dart';

/*
PESSOA 1 (Neru) — Página de login, comum ao Cliente e ao Colaborador.
1. Utilizador já conhecido no telemóvel: valida pelo hash, sem rede.
2. Utilizador novo: contacta a API /login/ e guarda-o localmente.
3. "Esqueceu-se da palavra-passe?" abre RecuperarPassword (código por e-mail).
Depois do login pede o /sync/ e volta à página inicial ("/"),
que decide o ecrã pelo perfil.
*/
class PaginaLogin extends StatefulWidget {
  const PaginaLogin({super.key});

  @override
  State<PaginaLogin> createState() => _PaginaLoginState();
}

class _PaginaLoginState extends State<PaginaLogin> {
  late TextEditingController _controladorEmail;
  late TextEditingController _controladorSenha;
  bool _mostrarSenha = false;
  bool _aEntrar = false;
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    _controladorEmail = TextEditingController();
    _controladorSenha = TextEditingController();
  }

  @override
  void dispose() {
    _controladorEmail.dispose();
    _controladorSenha.dispose();
    super.dispose();
  }

  void _alternarSenha() {
    setState(() {
      _mostrarSenha = !_mostrarSenha;
    });
  }

  Future<void> _entrar() async {
    final email = _controladorEmail.text.trim().toLowerCase();
    final password = _controladorSenha.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _mensagem = 'Preencha o e-mail e a palavra-passe.';
      });
      return;
    }

    setState(() {
      _aEntrar = true;
      _mensagem = 'A contactar o servidor (pode demorar até 1 minuto)...';
    });

    Servidor.ultimaResposta = '';
    final basededados = Basededados();
    bool valido;
    try {
      valido = await basededados.validarUtilizador(email, password);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aEntrar = false;
        _mensagem = 'Sem ligação ao servidor. Verifique a rede.';
      });
      return;
    }
    if (!mounted) return;
    if (!valido) {
      setState(() {
        _aEntrar = false;
        // 403 = conta pedida no site e ainda por aprovar
        _mensagem = Servidor.ultimaResposta.startsWith('403')
            ? 'A sua conta ainda aguarda aprovação do laboratório.'
            : 'E-mail ou palavra-passe incorretos.';
      });
      return;
    }

    // Sincronização logo após o login
    setState(() {
      _mensagem = 'A sincronizar os dados...';
    });
    var erro = await basededados.sincronizar();
    if (erro != null &&
        (Servidor.ultimaResposta.startsWith('401') ||
            Servidor.ultimaResposta.startsWith('403'))) {
      // Token guardado já não é aceite: pede um novo e tenta outra vez
      try {
        if (await basededados.renovarToken(email, password)) {
          erro = await basededados.sincronizar();
        }
      } catch (e) {
        erro = 'Sem ligação ao servidor. A usar os dados já guardados.';
      }
    }
    if (!mounted) return;
    setState(() {
      _aEntrar = false;
      _mensagem = '';
    });
    if (erro != null) {
      // Sem /sync/ a app abre na mesma, com os dados já guardados
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erro)));
    }
    context.go('/');
  }

  // Abre a recuperação com o e-mail já escrito; ao voltar mostra o resultado
  Future<void> _recuperarSenha() async {
    final resposta = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            RecuperarPassword(emailInicial: _controladorEmail.text.trim()),
      ),
    );
    if (resposta == null || !mounted) return;
    _controladorSenha.clear();
    setState(() {
      _mensagem = resposta;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          children: [
            const SizedBox(height: 110),
            const LogoLab(),
            const SizedBox(height: 14),
            const Center(
              child: TextoSecundario(
                texto: 'LABORATÓRIO DE PRÓTESE DENTÁRIA',
                tamanho: 11,
              ),
            ),
            const SizedBox(height: 100),
            TextField(
              controller: _controladorEmail,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controladorSenha,
              obscureText: !_mostrarSenha,
              decoration: InputDecoration(
                labelText: 'Palavra-passe',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: BotaoIcone(
                  icone: _mostrarSenha
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  aoPressionar: _alternarSenha,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                BotaoSecundario(
                  texto: 'Esqueceu-se da palavra-passe?',
                  aoPressionar: _recuperarSenha,
                ),
              ],
            ),
            Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
            const SizedBox(height: 24),
            BotaoPrincipal(
              texto: _aEntrar ? 'A entrar...' : 'Entrar',
              aoPressionar: _aEntrar ? null : _entrar,
            ),
          ],
        ),
      ),
    );
  }
}
