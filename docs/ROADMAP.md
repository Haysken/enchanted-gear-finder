# Roadmap de Implementação

O desenvolvimento deve seguir as fases abaixo em ordem. Ao concluir cada fase, atualize os checkboxes deste arquivo.

## Fase 0 — Descoberta e Planejamento
- [x] Inspecionar o workspace para detectar a versão da API e `## Interface:` do WoW Forever (ou perguntar ao usuário).
- [x] Propor o nome do addon e listar quais recursos extras de UX (da seção 3 do PRD) serão incluídos.
- [ ] Aguardar aprovação do plano antes de criar os arquivos Lua.

## Fase 1 — Fundação e Parser de Encantamentos
- [ ] Criar `.toc`, `Core.lua` e `Database.lua` com persistência em `SavedVariables`.
- [ ] Implementar `EnchantParser.lua` (`enchantId` + `GameTooltip` oculto + aprendizado automático de encantamentos).

## Fase 2 — Motor de Scan Paginado
- [ ] Implementar `Scanner.lua` com controle de estado (Idle, Scanning, Paused, Done).
- [ ] Integrar filtros de categoria/subcategoria de armas e gear diretamente na query da AH.
- [ ] Garantir tratamento seguro para fechamento da AH e itens não cacheados.

## Fase 3 — Interface e Filtros
- [ ] Construir `UI.lua` acoplada/integrada à Auction House.
- [ ] Adicionar seletor pesquisável de encantamentos, texto livre e filtros de arma/gear/slot.
- [ ] Implementar barra de progresso, controles do scan e tabela ordenável de resultados com tooltip.

## Fase 4 — Polimento, Extras e Testes
- [ ] Implementar recursos extras aprovados na Fase 0 (presets, filtros auxiliares, compra com confirmação).
- [ ] Adicionar comandos `/slash` úteis para abrir configuração e testar o parser em debug.
- [ ] Entregar um checklist curto de testes in-game.