# PROJECT_SPEC — Scanner de Itens Encantados na Auction House (WoW Forever)

## 1. Objetivo
Criar um Addon leve, confiável e dedicado para a Auction House (AH) do **WoW Forever (`1.60.1` / `Interface: 16001`)** que pesquisa e exibe **exclusivamente itens que possuam algum encantamento aplicado**, descartando qualquer item sem encantamento.

---

## 2. Requisitos Funcionais

### 2.1 Detecção Precisa de Encantamentos
- Analisar o `itemLink` / `itemString` de cada leilão individual para confirmar a presença de `enchantId > 0`.
- Identificar o nome/descrição real do encantamento em duas camadas:
  1. **Base interna** com encantamentos clássicos conhecidos (`enchantId -> nome`).
  2. **Scanner dinâmico via tooltip** (`C_TooltipInfo.GetHyperlink` com fallback para `GameTooltip` oculto, lendo especificamente a linha de encantamento permanente / verde) para suportar encantamentos customizados ou exclusivos do WoW Forever.
- Persistir novos encantamentos descobertos em `SavedVariables` (`EnchantedGearFinderDB`) para enriquecer automaticamente as opções de filtro ao longo do uso.

### 2.2 Filtro de Encantamento
- Opção **"Qualquer encantamento"** (lista todos os itens encantados encontrados).
- Seleção de **um ou mais encantamentos específicos** via seletor pesquisável (dropdown com busca/autocomplete, favoritos e destaque `NEW` para recém-descobertos).
- Campo de **busca parcial por texto** (match por nome ou atributo do encantamento, útil para encantamentos customizados).

### 2.3 Filtro de Tipo de Arma e Gear
- Seleção granular de categorias e subcategorias de equipamento:
  - **Armas (`classID = 2`):** 1H/2H Swords, Axes, Maces, Daggers, Polearms, Staves, Fist Weapons, Bows, Crossbows, Guns, Wands, Thrown, etc.
  - **Armaduras e Gear (`classID = 4`):** Cloth, Leather, Mail, Plate, Shields, Miscellaneous/Cloaks e filtro por slot (`inventoryType`: Head, Neck, Shoulders, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger, Trinket, Held In Off-Hand, etc.).
- **Otimização na Query:** Sempre que categorias/subcategorias/slots/níveis forem selecionados, aplicar esses filtros diretamente na chamada da API moderna da AH (`C_AuctionHouse.SendBrowseQuery` com `itemClassFilters`, `minLevel` e `maxLevel`) para evitar escanear consumíveis, reagentes e itens irrelevantes.

### 2.4 Scan Paginado Seguro (`C_AuctionHouse` em 2 Estágios)
- Varredura segura em 2 estágios via `C_AuctionHouse`, sem depender de `C_AuctionHouse.ReplicateItems` (`getAll`, que possui cooldown longo e risco de desconexão) nem de addons terceiros:
  1. **Estágio 1 (Browse):** `C_AuctionHouse.SendBrowseQuery` + paginação via `C_AuctionHouse.RequestMoreBrowseResults` (`AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` / `AUCTION_HOUSE_BROWSE_RESULTS_ADDED`).
  2. **Estágio 2 (Leilões individuais):** `C_AuctionHouse.SendSearchQuery(itemKey, sorts, true)` + `C_AuctionHouse.RequestMoreItemSearchResults` (`ITEM_SEARCH_RESULTS_UPDATED` / `ITEM_SEARCH_RESULTS_ADDED`), respeitando `C_AuctionHouse.IsThrottledMessageSystemReady()` e controle conservador de taxa de requisições.
- Barra de progresso clara (estágio, grupos/páginas processados, leilões analisados, itens encantados encontrados) com controles de **Iniciar**, **Pausar/Retomar** e **Cancelar**.

---

## 3. Espaço para Criatividade e UX (Recursos Aprovados)
1. **Aba integrada à janela da AH (`AuctionHouseFrame`)** com visual escuro, limpo e legível (compatível com `LibAHTab` se presente ou aba/painel próprio).
2. **Tabela de resultados ordenável** (Item com ícone/cor de raridade, Encantamento aplicado, Tipo/Slot, Nível requerido, Bid, Buyout) com tooltip completo no hover, `Shift+Click` (link no chat) e `Ctrl+Click` (Dressing Room).
3. **Ações rápidas com confirmação segura:** selecionar o item na AH (`AuctionHouseFrame:SelectBrowseResult`) ou comprar direto (`C_AuctionHouse.PlaceBid`) com diálogo de confirmação e revalidação do leilão.
4. **Presets/Favoritos** persistentes para salvar combinações recorrentes de *Encantamento(s) + Tipo de Gear + Filtros Auxiliares*.
5. **Filtros auxiliares + Re-filtragem local instantânea:** faixa de nível, raridade mínima, preço máximo de Buyout e "Apenas com Buyout", atualizando resultados em memória sem reescanear a AH.
6. **Catálogo vivo de encantamentos aprendidos** com badge `NEW` na sessão e marcação de favoritos.
7. **Alerta sonoro opcional** ao concluir o scan ou ao encontrar encantamento alvo.
8. **Comandos `/egf` e `/enchantfinder`** para abrir a interface, testar o parser (`/egf test <itemLink>`), inspecionar catálogo e resetar cache/posição.

---

## 4. Arquitetura e Padrões Técnicos

### 4.1 Compatibilidade de Cliente (WoW Forever — Verificado)
- **Cliente verificado em `D:\World of Warcraft\_forever_`:**
  - Product Flavor: `wowf` (`WOW_PROJECT_CAMELOT`, build `1.60.1`).
  - Número exato de `## Interface:` no `.toc`: **`16001`**.
  - API da Auction House: **Modern `C_AuctionHouse`** (`AuctionHouseFrame`), Lua 5.1, `C_Item`, `C_TooltipInfo`, e guardas defensivas para valores secretos (`issecretvalue`).

### 4.2 Estrutura Modular de Arquivos (`EnchantedGearFinder/`)
- `EnchantedGearFinder.toc` — Metadados (`## Interface: 16001`), `SavedVariables: EnchantedGearFinderDB` e ordem de carregamento.
- `Compat.lua` — Camada defensiva para `16001` (`issecretvalue`, wrappers seguros de `C_Item`, `C_AuctionHouse`, `C_TooltipInfo` + fallback `GameTooltip` oculto, formatação de moedas).
- `Core.lua` — Inicialização, gerenciamento de eventos, comandos `/egf` (`/enchantfinder`) e namespace privado.
- `Database.lua` — Tabela inicial de encantamentos clássicos conhecidos + gestão de cache de encantamentos aprendidos, favoritos, preferências e presets em `SavedVariables`.
- `EnchantParser.lua` — Extração de `enchantId` de `itemLink`/`itemString`, resolução em duas camadas (base + tooltip) e aprendizado automático.
- `Scanner.lua` — Motor de scan paginado em 2 estágios (`Idle`, `Scanning`, `Paused`, `Done`), throttling seguro, filtros na query e recuperação de itens não cacheados.
- `UI.lua` — Aba/painel acoplado à `AuctionHouseFrame`, seletores, filtros locais, tabela ordenável reciclável, presets e diálogo de confirmação de compra.

### 4.3 Regras de Código Lua (WoW API)
- **Zero poluição global:** Compartilhar módulos exclusivamente pela tabela privada do addon (`local addonName, ns = ...`).
- **Cache assíncrono:** Tratar itens ainda não cacheados pelo cliente (`GET_ITEM_INFO_RECEIVED` ou retry seguro) sem interromper o scan.
- **Resiliência:** Interromper e limpar o estado do scan imediatamente nos eventos `AUCTION_HOUSE_CLOSED` e `PLAYER_REGEN_DISABLED`, protegendo contra `issecretvalue` e garantindo zero Lua Errors.
- **Performance:** Evitar criar frames ou tabelas pesadas dentro de loops por item durante o scan; reutilizar linhas/widgets na tabela de resultados.
