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
- `EnchantedGearFinder/` — Código-fonte do addon (a ser criado a partir da Fase 1).

## Status Atual

- **Fase 0:** Inspeção do cliente concluída, nome (`EnchantedGearFinder`) e extras de UX aprovados, repositório Git/GitHub inicializado; aguardando confirmação da arquitetura `C_AuctionHouse` (`16001`) para iniciar a **Fase 1**.
