// Envio de e-mails pela API HTTPS do Brevo (o Render grátis bloqueia SMTP).
// Sem BREVO_API_KEY, o e-mail é só escrito no terminal (para testes).
const URL_BREVO = 'https://api.brevo.com/v3/smtp/email';

const escapar = (t) => String(t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

async function enviarEmail({ para, nome, assunto, texto, html }) {
  const chave = process.env.BREVO_API_KEY;
  if (!chave) {
    console.log(`\n===== E-MAIL (sem BREVO_API_KEY, não enviado) =====\nPara: ${para}\nAssunto: ${assunto}\n\n${texto}\n`);
    return true;
  }
  try {
    const resposta = await fetch(URL_BREVO, {
      method: 'POST',
      headers: { 'api-key': chave, 'content-type': 'application/json', accept: 'application/json' },
      body: JSON.stringify({
        sender: {
          name: process.env.EMAIL_NOME_REMETENTE || 'LAB Catarina Domingos',
          email: process.env.EMAIL_REMETENTE || 'admin@labcatdomingos.pt',
        },
        to: [{ email: para, ...(nome ? { name: nome } : {}) }],
        subject: assunto,
        textContent: texto,
        ...(html ? { htmlContent: html } : {}),
      }),
      signal: AbortSignal.timeout(10000),
    });
    if (!resposta.ok) console.error('Falha ao enviar e-mail:', resposta.status, await resposta.text());
    return resposta.ok;
  } catch (erro) {
    console.error('Falha ao enviar e-mail:', erro.message);
    return false;
  }
}

module.exports = { enviarEmail, escapar };
