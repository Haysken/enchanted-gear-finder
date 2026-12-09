# Checklist Curto de Testes In-Game — Enchanted Gear Finder (`v1.0.0`)

Execute este roteiro rápido dentro do **WoW Forever (`1.60.1` / `Interface: 16001`)** para validar o addon de ponta a ponta:

## 1. Carregamento e Diagnóstico (Fora da AH)
- [ ] Na tela de seleção de personagem, abrir **AddOns** e confirmar que `Enchanted Gear Finder` aparece **sem aviso de desatualizado** (`## Interface: 16001`).
- [ ] Entrar no jogo e executar `/egf status` — confirmar `Interface 16001`, `C_AuctionHouse=true`, `C_TooltipInfo=true` e todos os módulos (`Parser`, `Scanner`, `UI`) como `true`.
- [ ] Testar o parser em um item **sem** encantamento e em um **com** encantamento: `/egf test <Shift+Click no item>` (confirmar que o item sem encantamento reporta `enchantId = 0` e o encantado exibe nome + `enchantId`).
- [ ] Conferir `/egf catalog` e `/egf config` (testar `/egf config matchsound on` e `/egf config sound on`).

## 2. Integração na Auction House e Scan Paginado
- [ ] Falar com um Auctioneer e confirmar que a aba **"Enchanted"** aparece na janela da AH sem conflitar com as abas nativas nem com o `Auctionator`.
- [ ] Selecionar uma categoria enxuta para teste rápido (ex.: **Armas** -> **One-Handed Swords** ou **Armaduras** -> **Plate** + **Slot: Chest**) e clicar em **Iniciar Scan**.
- [ ] Confirmar que a barra de progresso avança suavemente (grupos, leilões analisados, encantados encontrados, ETA) e **nenhum item sem encantamento** aparece na tabela.
- [ ] Durante um scan ativo, clicar em **Pausar** e depois **Retomar** — confirmar retomada sem erros Lua e sem linhas duplicadas.
- [ ] Durante um scan ativo, **fechar a janela da AH (Esc)** — confirmar parada imediata sem Lua Errors.

## 3. Filtros Locais, Ordenação e Encantamentos Customizados
- [ ] Após um scan com resultados, alterar **Texto livre**, **Encantamento específico**, **Nível Min/Max**, **Raridade**, **Max G** e **Só Buyout** — confirmar filtragem **instantânea** sem disparar nova busca na AH.
- [ ] Clicar nos cabeçalhos das colunas (`ITEM`, `ENCANTAMENTO`, `SLOT`, `NVL`, `BID`, `BUYOUT`) para confirmar ordenação crescente/decrescente (itens sem Buyout permanecem ao final).
- [ ] Passar o mouse sobre uma linha (tooltip completo), testar `Shift+Click` (link no chat) e `Ctrl+Click` (Dressing Room).
- [ ] Se encontrar algum encantamento exclusivo/customizado do WoW Forever, confirmar a tag `[NEW]`, dar `/reload` e verificar se ele permanece listado no seletor de encantamentos (`SavedVariables`).

## 4. Presets e Ações Rápidas Seguras
- [ ] Configurar filtros favoritos, clicar em **Salvar**, nomear um preset (ex.: `Teste Twink`), clicar em **Limpar** e recarregar o preset pelo dropdown (ou `/egf preset Teste Twink`).
- [ ] Selecionar um resultado e clicar em **Selecionar na AH** — confirmar abertura direta do item na aba nativa da AH.
- [ ] Selecionar um resultado barato com Buyout e clicar em **Comprar Buyout** — confirmar que abre o modal de confirmação com nome, encantamento e valor exato (testar primeiro **Cancelar** e depois **Confirmar Compra** em um item barato se desejar validar a compra real).
