// Tema claro/escuro: guardado no browser (só preferência de quem vê)
(function () {
  var raiz = document.documentElement;
  var btn = document.getElementById("alternar-tema");
  if (btn) {
    btn.addEventListener("click", function () {
      var claro = raiz.getAttribute("data-tema") !== "claro";
      raiz.setAttribute("data-tema", claro ? "claro" : "escuro");
      try { localStorage.setItem("tema", claro ? "claro" : "escuro"); } catch (e) {}
    });
  }

  // Menu em ecrãs pequenos
  var menu = document.getElementById("abrir-menu");
  if (menu) {
    menu.addEventListener("click", function () {
      var aberta = menu.closest(".sidebar").classList.toggle("aberta");
      menu.setAttribute("aria-expanded", aberta ? "true" : "false");
    });
  }

  // Nova encomenda: acrescentar e remover trabalhos
  var lista = document.getElementById("trabalhos");
  var modelo = document.getElementById("modelo-trabalho");
  var adicionar = document.getElementById("adicionar-trabalho");
  if (lista && modelo && adicionar) {
    var proximo = lista.querySelectorAll(".trabalho-bloco").length;
    var renumerar = function () {
      lista.querySelectorAll(".trabalho-bloco").forEach(function (b, i) {
        var t = b.querySelector(".numero-trabalho");
        if (t) t.textContent = "Trabalho " + String(i + 1).padStart(2, "0");
        var r = b.querySelector(".remover-trabalho");
        if (r) r.hidden = lista.querySelectorAll(".trabalho-bloco").length === 1;
      });
    };
    adicionar.addEventListener("click", function () {
      var html = modelo.innerHTML.replace(/__i__/g, String(proximo++));
      var tmp = document.createElement("div");
      tmp.innerHTML = html.trim();
      lista.appendChild(tmp.firstChild);
      renumerar();
    });
    lista.addEventListener("click", function (ev) {
      if (ev.target.closest(".remover-trabalho")) {
        ev.target.closest(".trabalho-bloco").remove();
        renumerar();
      }
    });
    renumerar();
  }

  // Odontograma: selecionar/desselecionar uma arcada inteira
  var estadoArcadas = function (odonto) {
    odonto.querySelectorAll("[data-arcada]").forEach(function (b) {
      var caixas = odonto.querySelectorAll('[data-arcada-dentes="' + b.getAttribute("data-arcada") + '"] input[type=checkbox]');
      var todas = caixas.length > 0 && Array.prototype.every.call(caixas, function (c) { return c.checked; });
      b.setAttribute("aria-pressed", todas ? "true" : "false");
    });
  };
  document.addEventListener("click", function (ev) {
    var botao = ev.target.closest("[data-arcada]");
    if (!botao) return;
    var odonto = botao.closest(".odontograma");
    var caixas = odonto.querySelectorAll('[data-arcada-dentes="' + botao.getAttribute("data-arcada") + '"] input[type=checkbox]');
    var todas = Array.prototype.every.call(caixas, function (c) { return c.checked; });
    caixas.forEach(function (c) { c.checked = !todas; });   // se já estavam todos, limpa; senão seleciona todos
    estadoArcadas(odonto);
  });
  document.addEventListener("change", function (ev) {
    if (ev.target.matches(".odontograma input[type=checkbox]")) estadoArcadas(ev.target.closest(".odontograma"));
  });
  document.querySelectorAll(".odontograma").forEach(estadoArcadas);

  // Ficheiros: escolher várias vezes junta os novos aos anteriores (em vez de os substituir)
  var escolhidos = new WeakMap();
  var mostrarEscolhidos = function (input) {
    var dt = escolhidos.get(input);
    var lista = input.parentNode.querySelector(".ficheiros-escolhidos");
    if (!lista) {
      lista = document.createElement("ul");
      lista.className = "ficheiros-escolhidos";
      input.insertAdjacentElement("afterend", lista);
    }
    lista.innerHTML = "";
    Array.prototype.forEach.call(dt.files, function (f, i) {
      var li = document.createElement("li");
      var nome = document.createElement("span");
      nome.textContent = f.name + " · " + (f.size / 1048576).toFixed(1) + " MB";
      var tirar = document.createElement("button");
      tirar.type = "button";
      tirar.className = "btn secundario pequeno";
      tirar.textContent = "Remover";
      tirar.setAttribute("aria-label", "Remover " + f.name);
      tirar.addEventListener("click", function () {
        var novo = new DataTransfer();
        Array.prototype.forEach.call(dt.files, function (g, j) { if (j !== i) novo.items.add(g); });
        escolhidos.set(input, novo);
        input.files = novo.files;
        mostrarEscolhidos(input);
      });
      li.appendChild(nome);
      li.appendChild(tirar);
      lista.appendChild(li);
    });
    if (input.hasAttribute("data-obrigatorio")) input.required = dt.files.length === 0;
  };
  document.addEventListener("change", function (ev) {
    var input = ev.target;
    if (!input.matches("input[type=file][data-acumular]") || typeof DataTransfer === "undefined") return;
    var dt = escolhidos.get(input) || new DataTransfer();
    var chaves = Array.prototype.map.call(dt.files, function (f) { return f.name + f.size + f.lastModified; });
    Array.prototype.forEach.call(input.files, function (f) {
      if (chaves.indexOf(f.name + f.size + f.lastModified) === -1) dt.items.add(f);
    });
    escolhidos.set(input, dt);
    input.files = dt.files;
    mostrarEscolhidos(input);
  });

  // Datas com mínimo (ex.: próxima consulta): mensagem clara em vez da do browser
  document.querySelectorAll("input[type=date][min][data-msg-min]").forEach(function (input) {
    var validar = function () {
      input.setCustomValidity(input.value && input.value < input.min ? input.getAttribute("data-msg-min") : "");
    };
    input.addEventListener("input", validar);
    input.addEventListener("change", function () { validar(); input.reportValidity(); });
    validar();
  });

  // Tabelas: quando não cabem no espaço disponível, cada linha passa a cartão "coluna: valor"
  // (decide-se pela largura real do cartão, não só pela do ecrã — ver CSS table.empilhada)
  var tabelas = [];
  document.querySelectorAll("table").forEach(function (tabela) {
    var titulos = Array.prototype.map.call(tabela.querySelectorAll("thead th"), function (th) { return th.textContent.trim(); });
    if (!titulos.length) return;
    tabela.querySelectorAll("tbody tr").forEach(function (tr) {
      Array.prototype.forEach.call(tr.children, function (td, i) {
        if (titulos[i] && !td.hasAttribute("colspan")) td.setAttribute("data-label", titulos[i]);
      });
    });
    tabelas.push(tabela);
  });
  var ajustarTabelas = function () {
    tabelas.forEach(function (tabela) {
      tabela.classList.remove("empilhada");
      var caixa = tabela.parentElement, estilo = getComputedStyle(caixa);
      var util = caixa.clientWidth - parseFloat(estilo.paddingLeft) - parseFloat(estilo.paddingRight);
      if (tabela.scrollWidth > util + 1) tabela.classList.add("empilhada");
    });
  };
  var espera;
  window.addEventListener("resize", function () { clearTimeout(espera); espera = setTimeout(ajustarTabelas, 120); });
  ajustarTabelas();
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(ajustarTabelas);

  // Confirmação simples em botões com data-confirmar
  document.querySelectorAll("[data-confirmar]").forEach(function (el) {
    el.addEventListener("click", function (ev) {
      if (!window.confirm(el.getAttribute("data-confirmar"))) ev.preventDefault();
    });
  });
})();
