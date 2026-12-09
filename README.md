# Enchanted Gear Finder (`EnchantedGearFinder`) — v1.0.0

Addon dedicado para a **Auction House** de **World of Warcraft: Forever (`1.60.1` / `Interface: 16001`)** focado em localizar exclusivamente equipamentos que possuam encantamentos aplicados (`enchantId > 0`), descartando qualquer item sem encantamento.

## Ambiente-Alvo Verificado (`D:\World of Warcraft\_forever_`)

- **Cliente / Flavor:** World of Warcraft: Forever (`wowf` / `WOW_PROJECT_CAMELOT`, build `1.60.1`)
- **`## Interface:`** `16001`
- **API da Auction House:** API moderna `C_AuctionHouse` (`AuctionHouseFrame`, `SendBrowseQuery`, `SendSearchQuery`, `GetItemSearchResultInfo`, `PlaceBid`, `IsThrottledMessageSystemReady`)
- **Leitura de Tooltips:** `C_TooltipInfo.GetHyperlink` com fallback para `GameTooltip` oculto e proteção contra valores secretos (`issecretvalue`)

## Recursos Implementados

- **Detecção de encantamentos em duas camadas:** descarte instantâneo (zero alocação) de `enchantId == 0` no `itemLink` + catálogo interno de encantamentos clássicos verificados + leitura dinâmica de tooltip para aprender e persistir automaticamente encantamentos customizados do WoW Forever em `EnchantedGearFinderDB`.
- **Scan paginado seguro em 2 estágios (`C_AuctionHouse`):**
  1. `SendBrowseQuery` com filtros de classe (`Weapon`/`Armor`), subclasse, `inventoryType` (slot), faixa de nível e raridade aplicados direto no servidor.
  2. `SendSearchQuery` por `itemKey` respeitando `IsThrottledMessageSystemReady()` e janela conservadora (75 req / 60,5s), com **Pausar/Retomar/Cancelar**, proteção contra busca externa, parada imediata ao fechar a AH/entrar em combate e hidratação assíncrona via `GET_ITEM_INFO_RECEIVED`.
- **Aba integrada à Auction House ("Enchanted"):** tema escuro limpo compatível com `LibAHTab-1-0` (coexistência nativa com `Auctionator`) e fallback standalone.
- **Filtros completos com re-filtragem instantânea local:** seletor pesquisável multi-seleção de encantamentos (com badge `[NEW]` e favoritos `*`), texto livre, categoria/subtipo/slot, faixa de nível (`Min`/`Max`), raridade mínima, teto de Buyout em gold e toggle *"Só Buyout"*.
- **Tabela ordenável com reciclagem de linhas:** pool fixo de 11 linhas, ícones + cor de raridade, encantamento destacado em verde, tooltip completo no hover, `Shift+Click` (link no chat) e `Ctrl+Click` (Dressing Room).
- **Presets persistentes e ações rápidas seguras:** salvar/carregar/excluir presets de busca, botão **Selecionar na AH** (`SelectBrowseResult`), **Comprar Buyout** com modal de confirmação e revalidação do leilão (`C_AuctionHouse.PlaceBid`), e alerta sonoro configurável.

## Comandos Slash (`/egf` ou `/enchantfinder`)

- `/egf` — Abre/alterna a aba **Enchanted** na Auction House.
- `/egf config [sound|matchsound|autolearn|onlybuyout|debug] [on|off]` — Exibe/ajusta configurações.
- `/egf preset [nome]` — Lista ou carrega um preset salvo.
- `/egf scan [all|weapons|armor]` | `/egf pause` | `/egf resume` | `/egf stop` | `/egf results [limite]` — Controla o scan pelo chat.
- `/egf test <Shift+Click item>` — Testa extração de `enchantId` + parser de tooltip fora da AH.
- `/egf testid <enchantId>` — Consulta um `enchantId` no catálogo.
- `/egf catalog [busca]` — Exibe estatísticas e lista encantamentos conhecidos/aprendidos.
- `/egf status` | `/egf debug` | `/egf reset confirm` | `/egf resetui` — Diagnóstico e manutenção.

## Instalação

Copie a pasta `EnchantedGearFinder/` para:
```text
D:\World of Warcraft\_forever_\Interface\AddOns\EnchantedGearFinder
```

## Estrutura do Repositório

- `EnchantedGearFinder/` — Código-fonte do addon (`EnchantedGearFinder.toc`, `Compat.lua`, `Database.lua`, `EnchantParser.lua`, `Scanner.lua`, `UI.lua`, `Core.lua`).
- `tests/` — Testes unitários automatizados em Lua 5.1 (`test_phase1.lua` a `test_phase4.lua` — 39/39 passando).
- `docs/PROJECT_SPEC.md` — Especificação funcional e arquitetura técnica.
- `docs/ROADMAP.md` — Roadmap concluído (Fases 0 a 4).
- `docs/INGAME_TEST_CHECKLIST.md` — Checklist rápido de testes in-game.
- `docs/GIT_WORKFLOW.md` — Padrões de commits e sincronização com GitHub.
