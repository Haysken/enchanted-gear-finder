# Enchanted Gear Finder (`EnchantedGearFinder`)

Addon dedicado para a **Auction House** de **World of Warcraft: Forever (`1.60.1` / `Interface: 16001`)** focado em localizar exclusivamente equipamentos que possuam encantamentos aplicados (`enchantId > 0`), descartando itens sem encantamento.

## Ambiente-Alvo Detectado (Verificado em `D:\World of Warcraft\_forever_`)

- **Cliente / Flavor:** World of Warcraft: Forever (`wowf` / `WOW_PROJECT_CAMELOT`, build `1.60.1`)
- **`## Interface:`** `16001`
- **API da Auction House:** API moderna `C_AuctionHouse` (`AuctionHouseFrame`, `SendBrowseQuery`, `SendSearchQuery`, `GetItemSearchResultInfo`, `PlaceBid`, `IsThrottledMessageSystemReady`)
- **Leitura de Tooltips:** `C_TooltipInfo.GetHyperlink` com fallback para `GameTooltip` oculto e proteção contra valores secretos (`issecretvalue`)

## Recursos Planejados

- Detecção de encantamentos em duas camadas: `enchantId > 0` via `itemLink` + base interna de encantamentos clássicos + aprendizado dinâmico via tooltip (suporte a encantamentos customizados do WoW Forever em `SavedVariables`).
- Scan paginado seguro em 2 estágios (`SendBrowseQuery` com filtros de classe/subclasse/slot/nível no servidor -> `SendSearchQuery` por `itemKey` com respeito ao throttle da AH), sem depender de `ReplicateItems` (`getAll`) ou de addons terceiros.
- Filtros por encantamento ("Qualquer encantamento", seleção múltipla pesquisável, busca por texto), tipo de arma/armadura/slot, faixa de nível, raridade mínima, teto de Buyout e "Apenas com Buyout", com re-filtragem local instantânea pós-scan.
- Aba integrada à janela da Auction House (`AuctionHouseFrame`), tabela ordenável com tooltip completo (`Shift+Click` e `Ctrl+Click`), ações rápidas (selecionar na AH / compra direta com confirmação), presets salvos, alerta sonoro opcional e comandos `/egf` (`/enchantfinder`).

## Estrutura do Repositório

- `docs/PROJECT_SPEC.md` — Especificação funcional e requisitos técnicos.
- `docs/ROADMAP.md` — Acompanhamento incremental das fases de implementação.
- `docs/GIT_WORKFLOW.md` — Padrões de commits, branches e sincronização com GitHub.
- `EnchantedGearFinder/` — Código-fonte do addon (`EnchantedGearFinder.toc`, `Compat.lua`, `Database.lua`, `EnchantParser.lua`, `Scanner.lua`, `UI.lua`, `Core.lua`).
- `tests/` — Testes unitários automatizados em Lua 5.1 (`test_phase1.lua`, `test_phase2.lua`, `test_phase3.lua`).

## Status Atual

- **Fase 0:** Concluída.
- **Fase 1 (Fundação e Parser de Encantamentos):** Concluída (15/15 testes Lua 5.1 passando).
- **Fase 2 (Motor de Scan Paginado):** Concluída (9/9 testes Lua 5.1 passando).
- **Fase 3 (Interface e Filtros):** Concluída (8/8 testes Lua 5.1 passando; total 32/32).
- **Próximo passo:** Fase 4 — Polimento, Extras (presets, filtros auxiliares, compra segura com confirmação, alerta sonoro) e checklist de testes in-game.
