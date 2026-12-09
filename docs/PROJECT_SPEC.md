# PROJECT_SPEC — Scanner de Itens Encantados na Auction House (WoW Forever)

## 1. Objetivo
Criar um Addon leve, confiável e dedicado para a Auction House (AH) do **WoW Forever** que pesquisa e exibe **exclusivamente itens que possuam algum encantamento aplicado**, descartando qualquer item sem encantamento.

---

## 2. Requisitos Funcionais

### 2.1 Detecção Precisa de Encantamentos
- Analisar o `itemLink` / `itemString` de cada leilão para confirmar a presença de `enchantId > 0`.
- Identificar o nome/descrição real do encantamento em duas camadas:
  1. **Base interna** com encantamentos clássicos conhecidos.
  2. **Scanner dinâmico via `GameTooltip` oculto** (lendo a linha verde do encantamento) para suportar encantamentos customizados ou exclusivos do WoW Forever.
- Persistir novos encantamentos descobertos em `SavedVariables` para enriquecer automaticamente as opções de filtro ao longo do uso.

### 2.2 Filtro de Encantamento
- Opção **"Qualquer encantamento"** (lista todos os itens encantados encontrados).
- Seleção de **um ou mais encantamentos específicos** via seletor pesquisável (dropdown com busca/autocomplete).
- Campo de **busca parcial por texto** (match por nome ou atributo do encantamento, útil para encantamentos customizados).

### 2.3 Filtro de Tipo de Arma e Gear
- Seleção granular de categorias e subcategorias de equipamento:
  - **Armas:** 1H/2H Swords, Axes, Maces, Daggers, Polearms, Staves, Bows, Crossbows, Guns, Wands, Thrown, etc.
  - **Armaduras e Gear:** Cloth, Leather, Mail, Plate, Shields, Cloaks/Back e filtro por slot (Head, Shoulders, Chest, Wrist, Hands, Legs, Feet, Finger, etc.).
- **Otimização na Query:** Sempre que categorias/subcategorias forem selecionadas, aplicar esses filtros diretamente na chamada da API da AH (`QueryAuctionItems`) para evitar escanear consumíveis, reagentes e itens irrelevantes.

### 2.4 Scan Paginado Seguro
- Varredura página por página usando `CanSendAuctionQuery()` e `AUCTION_ITEM_LIST_UPDATE`.
- Não depender de `getAll` (evita cooldown longo e desconexões).
- Barra de progresso clara (página atual / total, itens analisados, itens encantados encontrados) com controles de **Iniciar**, **Pausar/Retomar** e **Cancelar**.

---

## 3. Espaço para Criatividade e UX
O agente tem autonomia para propor e construir melhorias que elevem a utilidade do addon para garimpar itens encantados, como:
- Aba integrada à janela da AH (ou painel acoplado) com visual escuro, limpo e legível.
- Tabela de resultados ordenável (Item com ícone/cor de raridade, Encantamento aplicado, Nível requerido, Bid, Buyout) com tooltip completo no hover.
- Ações rápidas de selecionar o item na AH ou comprar direto com confirmação de segurança.
- Presets/Favoritos para salvar combinações recorrentes de "Encantamento + Tipo de Gear".
- Filtros auxiliares (faixa de nível, raridade mínima, preço máximo de Buyout).

---

## 4. Arquitetura e Padrões Técnicos

### 4.1 Compatibilidade de Cliente (WoW Forever)
- **Detecção prévia obrigatória:** Antes de gerar código Lua, inspecionar o workspace (ex.: outros addons instalados) para confirmar:
  - Número exato de `## Interface:` no arquivo `.toc`.
  - Versão da API da Auction House (Classic Era 1.15.x vs. Vanilla 1.12.1).
- Caso não haja referência no workspace, perguntar ao usuário antes de implementar ou isolar a API em uma camada de compatibilidade segura.

### 4.2 Estrutura Modular de Arquivos
- `<AddonName>.toc` — Metadados, versão de Interface, `SavedVariables` e ordem de carregamento.
- `Core.lua` — Inicialização, gerenciamento de eventos, comandos `/slash` e namespace privado.
- `Database.lua` — Tabela inicial de encantamentos conhecidos + gestão de cache e presets em `Saved

### 4.3 Regras de Código Lua (WoW API)
- **Zero poluição global:** Compartilhar módulos exclusivamente pela tabela privada do addon (`local addonName, ns = ...`).
- **Cache assíncrono:** Tratar itens ainda não cacheados pelo cliente (`GET_ITEM_INFO_RECEIVED` ou retry seguro) sem interromper o scan.
- **Resiliência:** Interromper e limpar o estado do scan imediatamente no evento `AUCTION_HOUSE_CLOSED`, garantindo zero Lua Errors.
- **Performance:** Evitar criar frames ou tabelas pesadas dentro de loops por item durante o scan; reutilizar linhas/widgets na tabela de resultados.